module Main (main) where

import qualified Review
import Synaphe.Demo (scenarios, summary)
import System.Environment (getArgs)
import System.Exit (die)

main :: IO ()
main = do
  args <- getArgs
  case args of
    ("agent":commands) -> Review.run commands
    [] -> listScenarios
    ["--list"] -> listScenarios
    [name] | Just description <- summary name -> putStrLn ("Planned: " ++ description)
    _ -> die "Usage: synaphe-demo [--list | fx | agent COMMAND | edgar]"

listScenarios :: IO ()
listScenarios = do
  putStrLn "Synaphe examples"
  mapM_ (\(name, description) -> putStrLn (name ++ "  " ++ description)) scenarios
