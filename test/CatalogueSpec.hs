module CatalogueSpec (spec) where

import Data.List (nub)
import Synaphe.Demo (scenarios, summary)
import Test.Hspec (Spec, describe, it, shouldBe)
import Test.QuickCheck (elements, forAll)

spec :: Spec
spec = describe "scenario catalogue" $ do
  it "lists the three planned scenarios exactly once" $
    map fst scenarios `shouldBe` ["fx", "agent", "edgar"]
  it "resolves each listed name to a distinct description" $ do
    let descriptions = map snd scenarios
    nub descriptions `shouldBe` descriptions
  it "looks up every selected scenario" $
    forAll (elements scenarios) $ \(name, description) ->
      summary name == Just description
  it "rejects an unknown scenario" $
    summary "unknown" `shouldBe` Nothing
