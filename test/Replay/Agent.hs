module Replay.Agent (agent, rules, source, script) where

import Control.Monad (unless)
import Replay.Store (Binding(..), Caller(..))
import qualified Synaphe.AI as AI

type Claim = (String, String)

source :: Claim
source = ("S1", "provisional")

binding :: Binding
binding = Binding
  { family = "bounded-agent"
  , context = show source
  , codec = "cited-answer/v1"
  , budget = 3
  , action = "lookup-and-cite"
  , arguments = [fst source]
  }

rules :: AI.Rules Claim String Claim String
rules = AI.Rules (AI.Definition "lookup-and-cite" 1) resolve validate
  where
    resolve (key, value) call
      | AI.toolName call /= "lookup" = Left AI.UnknownTool
      | AI.arguments call /= key = Left (AI.InvalidArguments "unknown source")
      | otherwise = Right value
    validate expected [AI.Exchange call observed] claim@(key, value)
      | claim == expected && observed == value &&
        AI.toolName call == "lookup" && AI.arguments call == key =
          Right (value ++ " [" ++ key ++ "]")
    validate _ _ _ = Left "unsupported citation"

script :: IO () -> IO () -> AI.Host IO Claim String Claim
script countModel countTool = AI.Host model tool
  where
    model (key, _) exchanges = do
      countModel
      pure $ case exchanges of
        [] -> Right (AI.RequestTool (AI.Call "lookup-1" "lookup" key))
        [AI.Exchange call observed] -> Right (AI.Propose (AI.arguments call, observed))
        _ -> Left "unexpected exchange"
    tool _ value = countTool >> pure (Right value)

agent :: IO () -> IO () -> Caller String
agent countModel countTool = Caller binding $ do
  result <- AI.runLoop rules (script countModel countTool) (AI.RunId 1)
    (fromIntegral (budget binding)) source
  (outcome, trace) <- either fail pure result
  unless (AI.replay rules trace == Right outcome) (fail "agent trace disagrees with the live result")
  case outcome of
    AI.Proposed answer -> pure answer
    _ -> fail (show outcome)
