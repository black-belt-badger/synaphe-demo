module Replay.FilingSpec (spec) where

import Control.Monad (forM_)
import Replay.Filing (Filing(..), filing, validateDraft)
import Replay.Store (Caller(..))
import Test.Hspec (Spec, describe, it, shouldBe, shouldReturn)
import Test.QuickCheck (NonNegative(..), property)

spec :: Spec
spec = describe "offline filing analysis" $ do
  let original = Filing 1 [100] [120]
      draft = (1, 20, ["A", "B"])
      noop = pure ()
  it "returns the same cited change for either retrieval order" $ do
    let Caller ab first = filing noop noop original ["A", "B"]
        Caller ba second = filing noop noop original ["B", "A"]
    ab `shouldBe` ba
    first `shouldReturn` Just draft
    second `shouldReturn` Just draft
  it "abstains before inference when B is missing or contradictory" $
    forM_ [[], [120, 130]] $ \values -> do
      let Caller _ analyse = filing (fail "unexpected inference") noop
            (Filing 1 [100] values) ["B", "A"]
      analyse `shouldReturn` Nothing
  it "rejects a different revision, wrong difference or missing citation" $ do
    validateDraft original (2, 20, ["A", "B"]) `shouldBe` Nothing
    validateDraft original (1, 30, ["A", "B"]) `shouldBe` Nothing
    validateDraft original (1, 20, ["A"]) `shouldBe` Nothing
  it "accepts the signed difference for nonnegative whole-unit readings" $
    property $ \(NonNegative a) (NonNegative b) ->
      let claim = (1, b - a, ["A", "B"])
      in validateDraft (Filing 1 [a] [b]) claim == Just claim
