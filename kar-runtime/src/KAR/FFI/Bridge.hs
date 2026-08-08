{-# LANGUAGE ForeignFunctionInterface #-}
{-# LANGUAGE CApiFFI #-}

{-|
Module      : KAR.FFI.Bridge
Description : جسر FFI | C FFI Bridge
Copyright   : (c) Ahmad Ali Parr, 2026
License     : Proprietary
Maintainer  : ahmedparr93@gmail.com

Foreign Function Interface bridge between C kernel and Haskell runtime.
Marshals SystemIntent from C structs to Haskell types and back.

جسر الاستدعاء الأجنبي بين النواة والتشغيل
-}

module KAR.FFI.Bridge
    ( marshalIntent
    , unmarshalDecision
    , kar_evaluate_intent
    ) where

import KAR.Types.Intent
import KAR.Types.Decision
import KAR.Types.Resource
import KAR.PolicyEngine (evaluateIntent, PolicyContext(..))
import Foreign.Ptr (Ptr, nullPtr)
import Foreign.Storable
import Foreign.C.Types
import Foreign.C.String
import Foreign.Marshal.Alloc (alloca)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Unsafe as BSU
import qualified Data.Text.Encoding as TE
import Control.Monad (when)

-- | C struct SystemIntent (matches kernel definition)
data CIntent = CIntent
    { cIntentType    :: CUInt
    , cIntentPriority :: CUInt
    , cFlags         :: CUInt
    , cPayloadLen    :: CUInt
    , cGoalSchema    :: Ptr CChar  -- Max 1024 bytes
    , cPayloadData   :: Ptr ()
    , cTrustNonce    :: Ptr CUChar -- 32 bytes
    , cTimestampNs   :: CULong
    , cSourcePid     :: CUInt
    , cSourceUid     :: CUInt
    }

-- | C struct IntentResult (matches kernel definition)
data CResult = CResult
    { cStatus           :: CInt
    , cKarAction        :: CUInt
    , cResourceHandle   :: CULong
    , cBytesTransferred :: CSize
    , cWormSeal         :: Ptr CUChar  -- 32 bytes
    , cExecutionTimeNs  :: CULong
    , cKarAgentId       :: CUInt
    }

-- | Marshal C intent to Haskell Intent
-- تحويل النية من C إلى Haskell
marshalIntent :: Ptr CIntent -> IO (Maybe Intent)
marshalIntent ptr = do
    intentTypeRaw <- peek (cIntentType `fmap` peek ptr)
    priorityRaw <- peek (cIntentPriority `fmap` peek ptr)
    flags <- peek (cFlags `fmap` peek ptr)
    payloadLen' <- peek (cPayloadLen `fmap` peek ptr)
    goalSchemaPtr <- peek (cGoalSchema `fmap` peek ptr)
    payloadDataPtr <- peek (cPayloadData `fmap` peek ptr)
    trustNoncePtr <- peek (cTrustNonce `fmap` peek ptr)
    timestampNs' <- peek (cTimestampNs `fmap` peek ptr)
    sourcePid' <- peek (cSourcePid `fmap` peek ptr)
    sourceUid' <- peek (cSourceUid `fmap` peek ptr)

    -- Parse intent type
    case parseIntentType (fromIntegral intentTypeRaw) of
        Nothing -> return Nothing
        Just intentType' -> do
            -- Parse priority
            case parsePriority (fromIntegral priorityRaw) of
                Nothing -> return Nothing
                Just priority' -> do
                    -- Read goal schema (C string)
                    goalSchemaBytes <- BS.packCString goalSchemaPtr
                    let goalSchema' = parseGoalSchema goalSchemaBytes

                    -- Read trust nonce (32 bytes)
                    trustNonceBytes <- BSU.unsafePackCStringLen
                        (castPtr trustNoncePtr, 32)

                    -- Read payload data (if present)
                    payloadData' <- if payloadDataPtr == nullPtr
                        then return Nothing
                        else do
                            payload <- BSU.unsafePackCStringLen
                                (castPtr payloadDataPtr, fromIntegral payloadLen')
                            return (Just payload)

                    return $ Just Intent
                        { intentType = intentType'
                        , intentPriority = priority'
                        , intentFlags = fromIntegral flags
                        , payloadLen = fromIntegral payloadLen'
                        , goalSchema = goalSchema'
                        , payloadData = payloadData'
                        , trustNonce = TrustNonce trustNonceBytes
                        , timestampNs = fromIntegral timestampNs'
                        , sourcePid = fromIntegral sourcePid'
                        , sourceUid = fromIntegral sourceUid'
                        }

-- | Unmarshal Haskell PolicyDecision to C result
-- تحويل القرار من Haskell إلى C
unmarshalDecision :: PolicyDecision -> Ptr CResult -> IO ()
unmarshalDecision decision ptr = do
    let status = case decisionOutcome decision of
            Approve -> 0
            Reject _ -> -1002  -- EKAR_POLICY_REJECT
            Defer _ -> -1004   -- EKAR_TIMEOUT
            Negotiate -> -1002

    poke (cStatus `fmap` peek ptr) (fromIntegral status)
    poke (cExecutionTimeNs `fmap` peek ptr) (fromIntegral (estimatedCostNs decision))

    -- TODO: Fill remaining fields (resource handle, WORM seal, etc.)

-- | Main FFI entry point: evaluate intent from C kernel
-- نقطة الدخول الرئيسية من النواة
--
-- Called by C kernel worker threads:
-- @
-- extern int kar_evaluate_intent(struct SystemIntent *intent,
--                                 struct IntentResult *result);
-- @
foreign export ccall kar_evaluate_intent
    :: Ptr CIntent -> Ptr CResult -> IO CInt

kar_evaluate_intent :: Ptr CIntent -> Ptr CResult -> IO CInt
kar_evaluate_intent intentPtr resultPtr = do
    -- Marshal C intent to Haskell
    maybeIntent <- marshalIntent intentPtr
    case maybeIntent of
        Nothing -> return (-1000)  -- EINVALID_INTENT

        Just intent -> do
            -- Create policy context (TODO: get real system state from C)
            let systemRes = SystemResources
                    { memoryState = MemoryState 16000000000 8000000000 2000000000 0
                    , cpuState = CpuState 8 0.5 4
                    , thermalState = ThermalState 60 90 50
                    }
            let ctx = defaultPolicyContext systemRes

            -- Evaluate intent
            let decision = evaluateIntent ctx intent

            -- Unmarshal decision to C result
            unmarshalDecision decision resultPtr

            -- Return status
            return 0  -- Success

import Foreign.C.Types (CInt, CUInt, CULong, CSize, CUChar, CChar)
import Foreign.Marshal.Utils (castPtr)
import KAR.PolicyEngine (defaultPolicyContext)
