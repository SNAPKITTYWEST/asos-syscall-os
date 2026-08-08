{-|
Module      : KAR.TrustVerifier
Description : محقق الثقة | Trust Verifier
Copyright   : (c) Ahmad Ali Parr, 2026
License     : Proprietary
Maintainer  : ahmedparr93@gmail.com

Cryptographic trust verification. Validates Blake3 trust nonces
to prevent intent replay attacks and tampering.

التحقق التشفيري من nonce الثقة
-}

module KAR.TrustVerifier
    ( verifyTrustNonce
    , computeExpectedNonce
    ) where

import KAR.Types.Intent
import Crypto.Hash (Blake3, hash)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy as BL
import qualified Data.ByteString.Builder as BB
import Data.Word (Word32, Word64)
import qualified Data.Text.Encoding as TE

-- | Verify trust nonce against intent
-- التحقق من صحة nonce الثقة
verifyTrustNonce :: TrustNonce -> Intent -> Bool
verifyTrustNonce (TrustNonce provided) intent =
    let expected = computeExpectedNonce intent
    in provided == expected

-- | Compute expected trust nonce for intent
-- حساب nonce الثقة المتوقع
--
-- Blake3(intent_type || priority || goal_schema || timestamp)
computeExpectedNonce :: Intent -> BS.ByteString
computeExpectedNonce intent =
    let builder = mconcat
            [ BB.word32LE (intentTypeToWord32 (intentType intent))
            , BB.word32LE (priorityToWord32 (intentPriority intent))
            , BB.byteString (TE.encodeUtf8 (unGoalSchema (goalSchema intent)))
            , BB.word64LE (timestampNs intent)
            ]
        payload = BL.toStrict $ BB.toLazyByteString builder
        digest = hash payload :: Blake3
    in BS.pack $ show digest  -- TODO: Use proper Blake3 library extraction

-- | Convert IntentType to C uint32_t value
intentTypeToWord32 :: IntentType -> Word32
intentTypeToWord32 Allocate   = 0x01
intentTypeToWord32 IORead     = 0x02
intentTypeToWord32 IOWrite    = 0x03
intentTypeToWord32 NetSend    = 0x04
intentTypeToWord32 NetRecv    = 0x05
intentTypeToWord32 Compute    = 0x06
intentTypeToWord32 QueryState = 0x07
intentTypeToWord32 SealCommit = 0x08

-- | Convert Priority to C uint32_t value
priorityToWord32 :: Priority -> Word32
priorityToWord32 Background = 0
priorityToWord32 Normal     = 1
priorityToWord32 High       = 2
priorityToWord32 Critical   = 3
