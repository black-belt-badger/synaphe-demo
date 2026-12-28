module Replay.Filing (Filing(..), Draft, filing, validateDraft) where

import Replay.Store (Binding(..), Caller(..))

-- Each section must supply one unambiguous whole-unit figure.
data Filing = Filing Int [Int] [Int] deriving (Eq, Show)
type Draft = (Int, Int, [String]) -- revision, change in units, citations

-- Check the proposal against the application's source, including at publication.
validateDraft :: Filing -> Draft -> Maybe Draft
validateDraft (Filing revision [prior] [current]) draft@(seen, change, citations)
  | seen == revision
  , citations == ["A", "B"]
  , toInteger change == toInteger current - toInteger prior = Just draft
validateDraft _ _ = Nothing

-- Completion order is a schedule choice. Only the immutable evidence and
-- analysis request belong in the binding.
filing :: IO () -> IO () -> Filing -> [String] -> Caller (Maybe Draft)
filing model retrieve source@(Filing revision prior current) order =
  Caller binding analyse
  where
    binding = Binding "offline-filing" ("filing/" ++ show revision) "draft-v1" 3
      "analyse" ["A", show prior, "B", show current]
    fetch section = do
      retrieve
      pure (section, if section == "A" then prior else current)
    analyse
      | order `notElem` [["A", "B"], ["B", "A"]] = fail "expected sections A and B once each"
      | otherwise = do
          sections <- traverse fetch order
          case (lookup "A" sections, lookup "B" sections) of
            (Just [a], Just [b]) -> do
              model
              pure (validateDraft source (revision, b - a, ["A", "B"]))
            _ -> pure Nothing
