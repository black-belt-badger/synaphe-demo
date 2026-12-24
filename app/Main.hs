module Main (main) where

import Synaphe.Demo (scenarios, summary)
import System.Environment (getArgs)
import System.Exit (die)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [] -> listScenarios
    ["--list"] -> listScenarios
    [name] | Just description <- summary name -> putStrLn ("Planned: " ++ description)
    _ -> die "Usage: synaphe-demo [--list | fx | agent | edgar]"

listScenarios :: IO ()
listScenarios = do
  putStrLn "Planned Synaphe examples"
  mapM_ (\(name, description) -> putStrLn (name ++ "  " ++ description)) scenarios
