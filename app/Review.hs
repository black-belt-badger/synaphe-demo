module Review (run) where

import Control.Monad (unless, when)
import Data.IORef (newIORef, readIORef, writeIORef)
import qualified Database.SQLite.Simple as Q
import qualified Synaphe as S
import qualified Synaphe.Persistence as SQLite
import Synaphe.Storage
import Synaphe.Storage.Backend (Backend(..))
import Synaphe.Storage.Program
import System.Directory (createDirectory, makeAbsolute)
import System.FilePath ((</>))
import System.Posix.Signals (raiseSignal, sigKILL)
import Text.Read (readMaybe)
import qualified Bulletin as B

review, apply :: S.Label
review = S.Label "review"
apply = S.Label "apply"

spec :: Spec B.Draft B.Draft String B.Draft String String
spec = Spec wf bind (unframe "draft") (unframe "event") (frame "event")
  (frame "state") (frame "action") (frame "error") (frame "result")
  where
    bind draft@(rev,_,_) = Start (key rev) (formatOf spec) (frame "draft" draft) []
    policy = S.Policy S.MustResolve S.NoRepeat
    wf = S.Workflow (S.Definition "room-review" 1)
      (\_ draft -> Right (S.Await draft [S.Listen review])) step S.noSettlement (const policy)
    step _ draft (S.Signalled label choice) | label == review = case choice of
      "approve" -> Right (S.Await draft [S.send apply policy draft])
      "decline" -> Right (S.Complete "declined")
      "evidence" -> Right (S.Complete "needs-evidence")
      _ -> Left "invalid decision"
    step _ _ (S.Answer label _ result) | label == apply = Right (S.Complete result)
    step _ _ _ = Left "unexpected workflow input"

key :: Int -> StartKey
key rev = StartKey "room-7" "review" (frame "revision" rev)

data Case = Case (Storage IO) Authority Q.Connection

request :: Authority -> String -> Command a -> Request a
request a = Request a (Epoch 1) . OpId

submitKnown :: Storage IO -> Request a -> IO (Bool,a)
submitKnown port req = submit port req >>= \answer -> case answer of
  Applied value -> pure (True,value)
  Replayed value -> pure (False,value)
  BindingConflict -> fail "immutable request conflict"
  Aborted reason -> fail (show reason)
  InDoubt _ -> fail "uncertain submission: inspect and reconcile the same intent"

openCase :: Bool -> FilePath -> Q.Connection -> IO Case
openCase fresh dir db = do
  auth <- Authority <$> B.caseId db
  let open = if fresh then SQLite.initialize else SQLite.reopen
  store <- open (dir </> "workflow.db") (Backend auth (Epoch 1) [Program spec]) SQLite.Manual
  handle <- either (fail . show) pure store
  pure (Case (SQLite.storage handle) auth db)

propose :: Case -> IO ()
propose c@(Case port auth db) = do
  rev <- B.current db
  found <- observe port (Locate (key rev))
  case found of
    Right NotObserved -> do
      draft <- B.proposal db rev
      _ <- submitKnown port (request auth ("start/" ++ show rev) (StartOrLoad (identify spec draft)))
      pure ()
    Right (Found _) -> pure ()
    _ -> fail "cannot inspect existing proposal"
  inspect c rev

load :: Case -> Int -> IO (Run,B.Draft,Status)
load (Case port _ _) rev = do
  Right (Found (rid,_)) <- observe port (Locate (key rev))
  Right (Found image) <- observe port (ByRun rid)
  let Start _ _ body _ = binding image
  draft <- either (fail . show) pure (inputOf spec body)
  pure (rid,draft,status image)

inspect :: Case -> Int -> IO ()
inspect c rev = do
  (_,draft,state) <- load c rev
  putStrLn ("Proposal " ++ show draft)
  case state of
    Waiting -> putStrLn "pending"
    Completed output -> either (fail . show) putStrLn (unframe "result" output)
    Faulted err -> fail (show err)

-- One stable intent per run and operation. Only the matching confirmed Begin
-- can enter the receiver. A recovered Begin can only consult the receipt.
decide :: Case -> Int -> String -> String -> String -> IO ()
decide c@(Case port auth db) rev actor choice cut = do
  B.requireReviewer db actor
  (rid,draft,_) <- load c rev
  let tag name = show rid ++ "/" ++ name
      req name = request auth (tag name)
      emit name target event = do
        let env = Envelope rid (Message "room-7" actor (tag name)) target (putEvent spec event)
        (_,admission) <- submitKnown port (req name (Admit env))
        case admission of
          Inserted _ -> pure ()
          Existing _ -> pure ()
          _ -> fail (show admission)
        Right (Found plan) <- observe port (NextPlan rid)
        case plan of
          Just p@(Plan _ _ _ (Mail message _) _) | message == Message "room-7" actor (tag name) -> do
            (_,outcome) <- submitKnown port (req ("publish/" ++ name) (Publish p))
            case outcome of
              Saved (Accepted _) -> pure ()
              _ -> fail (show outcome)
          _ -> pure ()
        Right (Found (Resolved _ (Accepted (Turn committedRev _ _ _)))) <-
          observe port (MessageStatus env)
        pure committedRev
  decisionRev <- emit "decision" (LiveSignal review) choice
  (_,_,state) <- load c rev
  case state of
    Waiting | choice == "approve" -> do
      (_,Saved (Accepted (Turn _ _ _ (Just attempt)))) <-
        submitKnown port (req "claim" (Local rid decisionRev (Claim apply)))
      (_,Right grant) <- submitKnown port (req "lease" (Acquire rid attempt (Worker "review-cli") (Duration 1)))
      let effectKey = show (OperationKey auth rid apply)
      -- A definite rejection can be acknowledged directly on a fresh send.
      -- A missing receipt after a lost response must stay unresolved.
      freshResult <- newIORef Nothing
      delivery <- dispatchOnce port auth (Epoch 1) (OpId (tag "begin")) (OpId (tag "finish")) grant $ \info -> do
        unless (dispatchAction info == putAction spec draft && show (dispatchKey info) == effectKey)
          (fail "dispatch binding changed")
        when (cut == "--kill-before-write") (raiseSignal sigKILL)
        result <- B.commitCorrection db actor effectKey draft
        when (cut == "--kill-after-write") (raiseSignal sigKILL)
        writeIORef freshResult (Just result)
        pure Delivered
      result <- case delivery of
        Sent Delivered (Applied RecordedOutcome) -> readIORef freshResult
        NoSend (Replayed (Right _)) -> B.receipt db effectKey draft
        _ -> fail "unresolved dispatch"
      case result of
        Just resultText -> emit "ack" (Reply apply) resultText >> pure ()
        Nothing -> fail "unresolved: receiver has no confirming receipt"
    _ -> pure ()
  inspect c rev

run :: [String] -> IO ()
run args = case args of
  ["init",path] -> do
    dir <- makeAbsolute path
    createDirectory dir
    B.create dir
    B.withBulletin dir $ \db -> openCase True dir db >>= propose
  ["history",dir] -> B.withBulletin dir B.history
  ["edit",dir,"editor"] -> B.withBulletin dir $ \db -> B.requireReviewer db "editor" >> B.edit db
  ["propose",dir] -> existing dir propose
  ["inspect",dir,n] | Just rev <- readMaybe n -> existing dir (\c -> inspect c rev)
  (decision:dir:n:actor:flags) | decision `elem` ["approve","decline","evidence"],
    Just rev <- readMaybe n, Just cut <- cutOption flags ->
      existing dir (\c -> decide c rev actor decision cut)
  _ -> fail "usage: agent init|history|propose DIR / inspect DIR REV / approve|decline|evidence DIR REV ACTOR / edit DIR editor"
  where
    existing dir action = B.withBulletin dir $ \db -> openCase False dir db >>= action
    cutOption [] = Just ""
    cutOption [flag] | flag `elem` ["--kill-before-write","--kill-after-write"] = Just flag
    cutOption _ = Nothing
