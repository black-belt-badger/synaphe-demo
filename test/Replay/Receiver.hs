{-# LANGUAGE OverloadedStrings #-}
module Replay.Receiver
  ( withReceiver, create, revise, current, approve, receipt, writes, Decision(..) ) where

import Control.Exception (bracket)
import qualified Database.SQLite.Simple as Q
import Replay.Filing (Draft, Filing(..), validateDraft)
import System.FilePath ((</>))

-- The offline example has exactly one filing. Its revision is the publication
-- key, and the published row doubles as the receipt.
data Decision = Accepted | Stale | Mismatch deriving (Eq, Show)

withReceiver :: FilePath -> (Q.Connection -> IO a) -> IO a
withReceiver dir = bracket (Q.open (dir </> "publication.db")) Q.close

create :: Q.Connection -> IO ()
create db = Q.withTransaction db $ do
  Q.execute_ db "CREATE TABLE source (revision INTEGER PRIMARY KEY, a INTEGER, b INTEGER)"
  Q.execute_ db "INSERT INTO source VALUES (1, 100, 120)"
  Q.execute_ db "CREATE TABLE published (revision INTEGER PRIMARY KEY, delta INTEGER, citations TEXT)"

revise :: Q.Connection -> IO ()
revise db = Q.execute_ db "INSERT INTO source VALUES (2, 100, 130)"

current :: Q.Connection -> IO Filing
current db = do
  [(rev, a, b)] <- Q.query_ db "SELECT revision, a, b FROM source ORDER BY revision DESC LIMIT 1"
  pure (Filing rev [a] [b])

writes :: Q.Connection -> IO Int
writes db = do
  [Q.Only n] <- Q.query_ db "SELECT count(*) FROM published"
  pure n

receipt :: Q.Connection -> Draft -> IO (Maybe Decision)
receipt db (rev, delta, citations) = do
  rows <- Q.query db "SELECT delta, citations FROM published WHERE revision = ?" (Q.Only rev)
  pure $ case rows of
    [] -> Nothing
    [(d, refs)] | d == delta && refs == show citations -> Just Accepted
    _ -> Just Mismatch

-- Only this explicit application step can write. Recheck the reviewed draft
-- against current evidence in the same transaction that stores the receipt.
approve :: Q.Connection -> Draft -> IO Decision
approve db draft@(rev, delta, citations) = Q.withImmediateTransaction db $ do
  prior <- receipt db draft
  case prior of
    Just decision -> pure decision
    Nothing -> do
      source <- current db
      case validateDraft source draft of
        Nothing -> pure Stale
        Just _ -> do
          Q.execute db "INSERT INTO published VALUES (?, ?, ?)" (rev, delta, show citations)
          pure Accepted
