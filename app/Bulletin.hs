{-# LANGUAGE OverloadedStrings #-}
module Bulletin
  ( Draft, create, withBulletin, current, history, edit, proposal
  , caseId, requireReviewer, commitCorrection, receipt ) where

import Control.Exception (bracket)
import Control.Monad (unless)
import qualified Database.SQLite.Simple as Q
import qualified Synaphe.AI as AI
import System.Directory (doesFileExist)
import System.FilePath ((</>))

-- Expected document revision, evidence identifier and cited status.
type Draft = (Int,String,String)

create :: FilePath -> IO ()
create dir = bracket (Q.open (dir </> "bulletin.db")) Q.close $ \db -> Q.withTransaction db $ do
  Q.execute_ db "CREATE TABLE revisions (rev INTEGER PRIMARY KEY, status TEXT NOT NULL, effect TEXT UNIQUE, source TEXT)"
  Q.execute_ db "CREATE TABLE sources (id TEXT PRIMARY KEY, status TEXT NOT NULL)"
  Q.execute_ db "CREATE TABLE permissions (actor TEXT PRIMARY KEY)"
  Q.execute_ db "CREATE TABLE identity (id TEXT PRIMARY KEY)"
  Q.execute_ db "INSERT INTO identity VALUES (lower(hex(randomblob(16))))"
  Q.execute_ db "INSERT INTO revisions VALUES (1,'confirmed',NULL,NULL)"
  Q.execute_ db "INSERT INTO sources VALUES ('S1','provisional')"
  Q.execute_ db "INSERT INTO permissions VALUES ('editor')"

withBulletin :: FilePath -> (Q.Connection -> IO a) -> IO a
withBulletin dir action = do
  let path = dir </> "bulletin.db"
  exists <- doesFileExist path
  unless exists (fail "bulletin database missing")
  bracket (Q.open path) Q.close $ \db -> do
    Q.execute_ db "PRAGMA busy_timeout=5000"
    action db

caseId :: Q.Connection -> IO String
caseId db = do
  [Q.Only ident] <- Q.query_ db "SELECT id FROM identity"
  pure ident

current :: Q.Connection -> IO Int
current db = do
  [Q.Only rev] <- Q.query_ db "SELECT max(rev) FROM revisions"
  pure rev

history :: Q.Connection -> IO ()
history db = do
  rows <- Q.query_ db "SELECT rev,status,source FROM revisions ORDER BY rev"
  mapM_ print (rows :: [(Int,String,Maybe String)])

edit :: Q.Connection -> IO ()
edit db = Q.execute_ db "INSERT INTO revisions(rev,status) SELECT max(rev)+1,'edited' FROM revisions"

requireReviewer :: Q.Connection -> String -> IO ()
requireReviewer db actor = do
  rows <- Q.query db "SELECT actor FROM permissions WHERE actor=?" (Q.Only actor)
  unless (rows == [Q.Only actor]) (fail "unauthorized reviewer")

proposal :: Q.Connection -> Int -> IO Draft
proposal db rev = do
  sources <- Q.query_ db "SELECT id,status FROM sources"
  let call = AI.Call "lookup-1" "lookup" "S1"
      resolve () wanted
        | AI.toolName wanted /= "lookup" = Left AI.UnknownTool
        | Just value <- lookup (AI.arguments wanted) sources = Right value
        | otherwise = Left (AI.InvalidArguments "missing source")
      validate () [AI.Exchange seen value] draft@(expected,source,answer)
        | seen == call && expected == rev && source == "S1" && answer == value &&
          lookup source sources == Just answer = Right draft
      validate _ _ _ = Left "invalid citation or revision"
      rules = AI.Rules (AI.Definition "bulletin-model" 1) resolve validate
      model () exchanges = do
        putStrLn "model call"
        pure $ case exchanges of
          [] -> Right (AI.RequestTool call)
          [AI.Exchange seen value] | seen == call -> Right (AI.Propose (rev,"S1",value))
          _ -> Left "unexpected tool response"
      tool _ value = putStrLn "lookup S1" >> pure (Right value)
  Right (AI.Proposed draft,trace) <- AI.runLoop rules (AI.Host model tool) (AI.RunId 1) 3 ()
  unless (AI.replay rules trace == Right (AI.Proposed draft)) (fail "AI replay mismatch")
  pure draft

receipt :: Q.Connection -> String -> Draft -> IO (Maybe String)
receipt db key (expected,source,value) = do
  rows <- Q.query db "SELECT rev,source,status FROM revisions WHERE effect=?" (Q.Only key)
  case rows of
    [] -> pure Nothing
    [row] | row == (expected+1,source,value) -> pure (Just "accepted")
    _ -> fail "receipt binding conflict"

commitCorrection :: Q.Connection -> String -> String -> Draft -> IO String
commitCorrection db actor key draft@(rev,source,value) = Q.withImmediateTransaction db $ do
  requireReviewer db actor
  existing <- receipt db key draft
  case existing of
    Just answer -> pure answer
    Nothing -> do
      headRev <- current db
      evidence <- Q.query db "SELECT status FROM sources WHERE id=?" (Q.Only source)
      if headRev /= rev then pure "stale"
      else if evidence /= [Q.Only value] then pure "missing-evidence"
      else do
        Q.execute db "INSERT INTO revisions(rev,status,effect,source) VALUES (?,?,?,?)"
          (rev+1,value,key,source)
        pure "accepted"
