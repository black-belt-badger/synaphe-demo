module ReplaySpec (spec) where

import Control.Exception (Exception, throwIO)
import Control.Monad (forM_, replicateM_, void)
import Data.IORef (modifyIORef', newIORef, readIORef)
import qualified Replay.Agent as Agent
import qualified Replay.Filing as Filing
import qualified Replay.Receiver as Receiver
import Replay.Store
import System.IO.Temp (withSystemTempDirectory)
import Test.Hspec (Spec, around, describe, it, shouldBe, shouldReturn, shouldThrow)

-- Model and lookup/retrieval invocations, including all reopens.
counters :: IO (IO (), IO (), IO (Int, Int))
counters = do
  totals <- newIORef (0, 0)
  let model = modifyIORef' totals (\(m, t) -> (m + 1, t))
      tool = modifyIORef' totals (\(m, t) -> (m, t + 1))
  pure (model, tool, readIORef totals)

changes :: Binding -> [Binding]
changes b =
  [ b { family = family b ++ "/other" }
  , b { context = context b ++ "/next" }
  , b { codec = codec b ++ "/next" }
  , b { budget = budget b + 1 }
  , b { action = action b ++ "/other" }
  , b { arguments = arguments b ++ ["extra"] }
  ]

data LostAnswer = LostAnswer deriving Show
instance Exception LostAnswer

spec :: Spec
spec = describe "R4 with independent SQLite callers" $ around (withSystemTempDirectory "replay") $ do
  it "binds all six fields for both callers before decoding or doing work" $ \dir -> do
    (model, tool, counts) <- counters
    let agent@(Caller a ask) = Agent.agent model tool
        report@(Caller f analyse) = Filing.filing model tool (Filing.Filing 1 [100] [120]) ["A", "B"]
        claim = "provisional [S1]"
        draft = Just (1, 20, ["A", "B"])
    store <- initialize dir
    Receiver.withReceiver dir Receiver.create
    runCaller store 1 agent `shouldReturn` Recorded claim
    counts `shouldReturn` (2, 1)
    runCaller store 2 report `shouldReturn` Recorded draft
    counts `shouldReturn` (3, 3)

    restored <- reopen dir
    runCaller restored 1 agent `shouldReturn` Historical claim
    runCaller restored 2 report `shouldReturn` Historical draft
    Receiver.withReceiver dir Receiver.writes `shouldReturn` 0
    runCaller restored 1 report `shouldReturn` Conflict
    runCaller restored 2 agent `shouldReturn` Conflict
    forM_ (changes a) $ \changed ->
      runCaller restored 1 (Caller changed ask) `shouldReturn` Conflict
    forM_ (changes f) $ \changed ->
      runCaller restored 2 (Caller changed analyse) `shouldReturn` Conflict
    again <- reopen dir
    runCaller again 1 agent `shouldReturn` Historical claim
    runCaller again 2 report `shouldReturn` Historical draft
    counts `shouldReturn` (3, 3)
    Receiver.withReceiver dir Receiver.writes `shouldReturn` 0

  it "replays missing and contradictory evidence as abstentions" $ \dir -> do
    (model, retrieve, counts) <- counters
    let analyse b = Filing.filing model retrieve (Filing.Filing 1 [100] b) ["B", "A"]
        cases = [(1, analyse []), (2, analyse [120, 130])]
    store <- initialize dir
    Receiver.withReceiver dir Receiver.create
    forM_ cases $ \(n, caller) -> runCaller store n caller `shouldReturn` Recorded Nothing
    counts `shouldReturn` (0, 4)
    restored <- reopen dir
    forM_ cases $ \(n, caller) -> runCaller restored n caller `shouldReturn` Historical Nothing
    counts `shouldReturn` (0, 4)
    Receiver.withReceiver dir Receiver.writes `shouldReturn` 0

  it "holds an interrupted start instead of repeating an unrecorded answer" $ \dir -> do
    (model, tool, counts) <- counters
    let caller@(Caller original ask) = Agent.agent model tool
        cut = Caller original (ask <* throwIO LostAnswer)
    store <- initialize dir
    runCaller store 1 cut `shouldThrow` (\LostAnswer -> True)
    restored <- reopen dir
    runCaller restored 1 caller `shouldReturn` Held
    runCaller restored 1 caller `shouldReturn` Held
    counts `shouldReturn` (2, 1)

  it "rejects a stale approval twice and recovers only the revised publication" $ \dir -> do
    (model, retrieve, counts) <- counters
    let analyse = Filing.filing model retrieve
        receiver = Receiver.withReceiver dir
    store <- initialize dir
    old <- receiver $ \db -> Receiver.create db >> Receiver.current db
    Recorded (Just draft) <- runCaller store 1 (analyse old ["A", "B"])
    draft `shouldBe` (1, 20, ["A", "B"])
    counts `shouldReturn` (1, 2)
    updated <- receiver $ \db -> Receiver.revise db >> Receiver.current db

    restored <- reopen dir
    let revised = analyse updated ["B", "A"]
    -- A lookup by ordinal alone would silently return the previous increase.
    slotOnly restored 1 revised `shouldReturn` Historical (Just draft)
    runCaller restored 1 revised `shouldReturn` Conflict
    runCaller restored 1 (analyse old ["B", "A"]) `shouldReturn` Historical (Just draft)
    receiver $ \db -> do
      Receiver.writes db `shouldReturn` 0
      replicateM_ 2 (Receiver.approve db draft `shouldReturn` Receiver.Stale)
      Receiver.receipt db draft `shouldReturn` Nothing
      Receiver.writes db `shouldReturn` 0
    counts `shouldReturn` (1, 2)

    Recorded (Just reviewed) <- runCaller restored 2 revised
    reviewed `shouldBe` (2, 30, ["A", "B"])
    counts `shouldReturn` (2, 4)
    -- Drop the acknowledgement and close the connection after the commit.
    receiver $ \db -> do
      Receiver.writes db `shouldReturn` 0
      void (Receiver.approve db reviewed)
    again <- reopen dir
    Historical (Just recovered) <- runCaller again 2 revised
    recovered `shouldBe` reviewed
    receiver $ \db -> do
      Receiver.receipt db recovered `shouldReturn` Just Receiver.Accepted
      Receiver.receipt db (2, 20, ["A", "B"]) `shouldReturn` Just Receiver.Mismatch
      Receiver.approve db recovered `shouldReturn` Receiver.Accepted
      Receiver.writes db `shouldReturn` 1
    counts `shouldReturn` (2, 4)
