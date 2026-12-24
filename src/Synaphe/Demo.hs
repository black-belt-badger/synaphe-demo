module Synaphe.Demo (scenarios, summary) where

scenarios :: [(String, String)]
scenarios =
  [ ("fx", "Quote and order lifecycle with the workflow engine")
  , ("agent", "Local Ollama tool loop without durable storage")
  , ("edgar", "Filing analysis with approval across a restart")
  ]

summary :: String -> Maybe String
summary name = lookup name scenarios
