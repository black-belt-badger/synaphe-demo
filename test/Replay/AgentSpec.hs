module Replay.AgentSpec (spec) where

import Replay.Agent (rules, script, source)
import qualified Synaphe.AI as AI
import Test.Hspec (Spec, describe, it, shouldBe)

spec :: Spec
spec = describe "bounded agent evidence" $ do
  it "rejects a correct guess without an observed lookup" $
    AI.validateProposal rules source [] source `shouldBe` Left "unsupported citation"
  it "rejects an answer contradicted by the observation" $ do
    let changed = AI.Exchange (AI.Call "lookup-1" "lookup" "S1") "confirmed"
    AI.validateProposal rules source [changed] source `shouldBe` Left "unsupported citation"
  it "exhausts zero budget before invoking either callback" $ do
    let host = script (fail "unexpected model call") (fail "unexpected tool call")
    result <- AI.runLoop rules host (AI.RunId 1) 0 source
    fmap fst result `shouldBe` Right AI.BudgetExhausted
