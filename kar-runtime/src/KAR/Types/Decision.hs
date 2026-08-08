{-# LANGUAGE DeriveGeneric #-}
{-# LANGUAGE DeriveAnyClass #-}

{-|
Module      : KAR.Types.Decision
Description : Policy decision types
Copyright   : (c) Ahmad Ali Parr, 2026
License     : Proprietary
Maintainer  : ahmedparr93@gmail.com

Policy engine decision types that determine how intents are executed.
-}

module KAR.Types.Decision
    ( PolicyDecision(..)
    , DecisionOutcome(..)
    , ResourceAllocation(..)
    , RecoveryStrategy(..)
    , executionCost
    ) where

import Data.Word (Word32, Word64)
import GHC.Generics (Generic)
import Data.Aeson (ToJSON, FromJSON)

-- | Policy decision outcome
data DecisionOutcome
    = Approve          -- ^ Intent approved, proceed with execution
    | Reject Text      -- ^ Intent rejected, reason provided
    | Defer Word32     -- ^ Defer for N milliseconds (backpressure)
    | Negotiate        -- ^ Requires negotiation (Phase 3+)
    deriving (Eq, Show, Generic, ToJSON, FromJSON)

-- | Resource allocation for approved intent
data ResourceAllocation = ResourceAllocation
    { allocMemoryBytes :: !Word64   -- ^ Memory to allocate (bytes)
    , allocCpuShares   :: !Word32   -- ^ CPU shares (proportion)
    , allocIoPriority  :: !Word32   -- ^ I/O priority class
    , allocTimeout     :: !Word32   -- ^ Execution timeout (ms)
    } deriving (Eq, Show, Generic, ToJSON, FromJSON)

-- | Error recovery strategy
data RecoveryStrategy
    = RetryImmediate        -- ^ Retry immediately
    | RetryWithBackoff Word32  -- ^ Retry after N ms
    | FallbackAgent Word32  -- ^ Fallback to different agent
    | GracefulFail          -- ^ Return error to user
    deriving (Eq, Show, Generic, ToJSON, FromJSON)

-- | Complete policy decision
data PolicyDecision = PolicyDecision
    { decisionOutcome   :: !DecisionOutcome
    , resourceAlloc     :: !(Maybe ResourceAllocation)
    , recoveryStrategy  :: !RecoveryStrategy
    , estimatedCostNs   :: !Word64
    , trustVerified     :: !Bool
    , policyReason      :: !Text
    } deriving (Eq, Show, Generic, ToJSON, FromJSON)

-- | Calculate execution cost from resource allocation
executionCost :: ResourceAllocation -> Word64
executionCost ResourceAllocation{..} =
    let memCost = allocMemoryBytes `div` 1000  -- 1µs per KB
        cpuCost = fromIntegral allocCpuShares * 100  -- 100ns per share
        ioCost  = fromIntegral allocIoPriority * 1000  -- 1µs per priority level
    in memCost + cpuCost + ioCost

import Data.Text (Text)
