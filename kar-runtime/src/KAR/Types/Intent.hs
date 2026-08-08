{-# LANGUAGE DeriveGeneric #-}
{-# LANGUAGE DeriveAnyClass #-}

{-|
Module      : KAR.Types.Intent
Description : Intent type definitions (mirrors C structs)
Copyright   : (c) Ahmad Ali Parr, 2026
License     : Proprietary
Maintainer  : ahmedparr93@gmail.com

Intent payload types that mirror the C structures from intent_schema.h.
These are used for FFI marshalling between kernel and Haskell runtime.
-}

module KAR.Types.Intent
    ( Intent(..)
    , IntentType(..)
    , Priority(..)
    , GoalSchema(..)
    , TrustNonce(..)
    , parseIntentType
    , parsePriority
    , parseGoalSchema
    ) where

import Data.Word (Word32, Word64)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import GHC.Generics (Generic)
import Data.Aeson (ToJSON, FromJSON)

-- | Intent type enumeration (matches C constants)
data IntentType
    = Allocate       -- ^ INTENT_ALLOCATE (0x01)
    | IORead         -- ^ INTENT_IO_READ (0x02)
    | IOWrite        -- ^ INTENT_IO_WRITE (0x03)
    | NetSend        -- ^ INTENT_NET_SEND (0x04)
    | NetRecv        -- ^ INTENT_NET_RECV (0x05)
    | Compute        -- ^ INTENT_COMPUTE (0x06)
    | QueryState     -- ^ INTENT_QUERY_STATE (0x07)
    | SealCommit     -- ^ INTENT_SEAL_COMMIT (0x08)
    deriving (Eq, Show, Generic, ToJSON, FromJSON)

-- | Priority level enumeration
data Priority
    = Background     -- ^ PRIORITY_BACKGROUND (0)
    | Normal         -- ^ PRIORITY_NORMAL (1)
    | High           -- ^ PRIORITY_HIGH (2)
    | Critical       -- ^ PRIORITY_CRITICAL (3)
    deriving (Eq, Ord, Show, Generic, ToJSON, FromJSON)

-- | Goal schema (parsed from C string)
newtype GoalSchema = GoalSchema
    { unGoalSchema :: Text
    } deriving (Eq, Show, Generic, ToJSON, FromJSON)

-- | Trust nonce (32-byte Blake3 hash)
newtype TrustNonce = TrustNonce
    { unTrustNonce :: ByteString
    } deriving (Eq, Show, Generic)

-- | Intent payload (matches SystemIntent from C)
data Intent = Intent
    { intentType     :: !IntentType
    , intentPriority :: !Priority
    , intentFlags    :: !Word32
    , payloadLen     :: !Word32
    , goalSchema     :: !GoalSchema
    , payloadData    :: !(Maybe ByteString)  -- Nullable pointer
    , trustNonce     :: !TrustNonce
    , timestampNs    :: !Word64
    , sourcePid      :: !Word32
    , sourceUid      :: !Word32
    } deriving (Eq, Show, Generic)

-- | Parse IntentType from C uint32_t
parseIntentType :: Word32 -> Maybe IntentType
parseIntentType 0x01 = Just Allocate
parseIntentType 0x02 = Just IORead
parseIntentType 0x03 = Just IOWrite
parseIntentType 0x04 = Just NetSend
parseIntentType 0x05 = Just NetRecv
parseIntentType 0x06 = Just Compute
parseIntentType 0x07 = Just QueryState
parseIntentType 0x08 = Just SealCommit
parseIntentType _    = Nothing

-- | Parse Priority from C uint32_t
parsePriority :: Word32 -> Maybe Priority
parsePriority 0 = Just Background
parsePriority 1 = Just Normal
parsePriority 2 = Just High
parsePriority 3 = Just Critical
parsePriority _ = Nothing

-- | Parse GoalSchema from C null-terminated string
parseGoalSchema :: ByteString -> GoalSchema
parseGoalSchema bs =
    let text = TE.decodeUtf8 $ BS.takeWhile (/= 0) bs
    in GoalSchema text
