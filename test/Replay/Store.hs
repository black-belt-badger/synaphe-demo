{-# LANGUAGE DeriveGeneric #-}
module Replay.Store
  ( Binding(..), Caller(..), Answer(..), initialize, reopen, runCaller, slotOnly ) where

import Data.Binary (Binary)
import GHC.Generics (Generic)
import qualified Synaphe as S
import qualified Synaphe.Persistence as SQLite
import Synaphe.Storage hiding (Recorded)
import Synaphe.Storage.Backend (Backend(..))
import Synaphe.Storage.Program
import System.FilePath ((</>))

-- Both callers share the same occupied ordinal. None of the six fields may
-- select a new slot when a caller changes its request.
data Binding = Binding
  { family :: String, context :: String, codec :: String
  , budget :: Int, action :: String, arguments :: [String]
  } deriving (Eq, Show, Generic)
instance Binary Binding

data Caller a = Caller Binding (IO a)
data Answer a = Recorded a | Historical a | Conflict | Held deriving (Eq, Show)

key :: Int -> StartKey
key n = StartKey "demo" "observation" (frame "ordinal" n)

-- A host records the whole caller result as one observation. This workflow
-- cannot schedule a business effect. The filing receiver is a separate step.
program :: Spec (Int, Binding) () Frame () String Frame
program = Spec flow bind (unframe "request") Right id
  (frame "state") (frame "action") (frame "error") id
  where
    bind input@(n, _) = Start (key n) (formatOf program) (frame "request" input) []
    flow = S.Workflow (S.Definition "demo-observation" 1)
      (\_ _ -> Right (S.Await () [S.Listen answer])) step S.noSettlement
      (const (S.Policy S.MustResolve S.NoRepeat))
    step _ () (S.Signalled label body) | label == answer = Right (S.Complete body)
    step _ () _ = Left "unexpected observation"

answer :: S.Label
answer = S.Label "answer"

owner :: Authority
owner = Authority "demo-replay"

initialize, reopen :: FilePath -> IO (Storage IO)
initialize = open SQLite.initialize
reopen = open SQLite.reopen

open :: (FilePath -> Backend -> SQLite.Clock -> IO (Either Failure SQLite.SQLite))
     -> FilePath -> IO (Storage IO)
open connect dir = do
  result <- connect (dir </> "observations.db") (Backend owner (Epoch 1) [Program program]) SQLite.Manual
  either (fail . show) (pure . SQLite.storage) result

saved :: Binary a => Storage IO -> Run -> String -> IO (Answer a)
saved port rid tag = do
  Right (Found image) <- observe port (ByRun rid)
  case status image of
    Completed body -> either (fail . show) (pure . Historical) (unframe tag body)
    Waiting -> pure Held
    Faulted err -> fail (show err)

runCaller :: Binary a => Storage IO -> Int -> Caller a -> IO (Answer a)
runCaller port n (Caller intent invoke) = do
  let request name = Request owner (Epoch 1) (OpId (name ++ "/" ++ show n))
      start = identify program (n, intent)
      command = request "start" (StartOrLoad start)
  result <- submit port command
  business <- observe port (Business start)
  outcome <- observe port (Outcome command)
  case (result, business, outcome) of
    (Applied (Created rid), Right (Found target), Right (Found (Created recorded)))
      | rid == target && rid == recorded -> do
          value <- invoke
          let msg = Message "demo" "caller" (show n)
              envelope = Envelope rid msg (LiveSignal answer) (frame (codec intent) value)
          Applied (Inserted _) <- submit port (request "admit" (Admit envelope))
          Right (Found (Just plan)) <- observe port (NextPlan rid)
          Applied (Saved (Accepted _)) <- submit port (request "commit" (Publish plan))
          pure (Recorded value)
    (Replayed (Created rid), Right (Found target), Right (Found (Created recorded)))
      | rid == target && rid == recorded -> saved port rid (codec intent)
    (BindingConflict, Right DifferentBinding, Right DifferentBinding) -> pure Conflict
    _ -> fail "start receipt and business binding disagree or are unavailable"

-- Deliberately broken control. The slot alone says nothing about the evidence.
slotOnly :: Binary a => Storage IO -> Int -> Caller a -> IO (Answer a)
slotOnly port n (Caller intent _) = do
  Right (Found (rid, _)) <- observe port (Locate (key n))
  saved port rid (codec intent)
