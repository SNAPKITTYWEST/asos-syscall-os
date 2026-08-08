{-|
Module      : KAR.ResourceNegotiator
Description : مفاوض الموارد | Resource Negotiator
Copyright   : (c) Ahmad Ali Parr, 2026
License     : Proprietary
Maintainer  : ahmedparr93@gmail.com

Resource negotiation logic. Given current system state and intent requirements,
determines if resources can be allocated and produces allocation strategy.

منطق التفاوض على الموارد بناءً على حالة النظام
-}

module KAR.ResourceNegotiator
    ( negotiateResources
    , estimateMemoryNeeds
    , estimateCpuNeeds
    ) where

import KAR.Types.Intent
import KAR.Types.Decision (ResourceAllocation(..))
import KAR.Types.Resource
import Data.Word (Word64, Word32)

-- | Negotiate resource allocation for intent
-- تفاوض تخصيص الموارد للنية
negotiateResources
    :: SystemResources
    -> ResourceConstraints
    -> Intent
    -> Maybe ResourceAllocation
negotiateResources sys constraints intent =
    let memNeeded = estimateMemoryNeeds intent
        cpuNeeded = estimateCpuNeeds intent
        timeout = estimateTimeout intent

        -- Check if resources are available
        memOk = memNeeded <= remainingMemory (memoryState sys)
        cpuOk = cpuNeeded <= fromIntegral (cpuCount (cpuState sys)) * 100
        tempOk = currentTempC (thermalState sys) < maxTempCelsius constraints

    in if memOk && cpuOk && tempOk
        then Just $ ResourceAllocation
            { allocMemoryBytes = memNeeded
            , allocCpuShares = cpuNeeded
            , allocIoPriority = priorityToIoClass (intentPriority intent)
            , allocTimeout = timeout
            }
        else Nothing

-- | Estimate memory needs based on intent type and payload
-- تقدير احتياجات الذاكرة
estimateMemoryNeeds :: Intent -> Word64
estimateMemoryNeeds intent =
    let baseMemory = 4096  -- 4KB baseline
        payloadMem = fromIntegral (payloadLen intent)
        typeMem = case intentType intent of
            Allocate   -> payloadMem * 2  -- Need buffer space
            IORead     -> payloadMem      -- Read buffer
            IOWrite    -> payloadMem      -- Write buffer
            NetSend    -> payloadMem + 8192  -- + TCP buffer
            NetRecv    -> payloadMem + 8192  -- + TCP buffer
            Compute    -> payloadMem * 4  -- Compute workspace
            QueryState -> 16384           -- Fixed 16KB
            SealCommit -> payloadMem + 32 -- + hash storage
    in baseMemory + typeMem

-- | Estimate CPU shares needed
-- تقدير احتياجات المعالج
estimateCpuNeeds :: Intent -> Word32
estimateCpuNeeds intent =
    case intentPriority intent of
        Critical   -> 100  -- Full core
        High       -> 75   -- 75% of core
        Normal     -> 50   -- 50% of core
        Background -> 25   -- 25% of core

-- | Estimate execution timeout (milliseconds)
estimateTimeout :: Intent -> Word32
estimateTimeout intent =
    case intentType intent of
        Allocate   -> 100    -- Fast memory operation
        IORead     -> 1000   -- Up to 1s for I/O
        IOWrite    -> 2000   -- Up to 2s for durable writes
        NetSend    -> 5000   -- Network can be slow
        NetRecv    -> 5000
        Compute    -> 10000  -- Up to 10s for compute
        QueryState -> 50     -- Very fast
        SealCommit -> 500    -- Crypto seal

-- | Map priority to I/O priority class
priorityToIoClass :: Priority -> Word32
priorityToIoClass Critical   = 0  -- RT_CLASS
priorityToIoClass High       = 1  -- BE_CLASS high
priorityToIoClass Normal     = 2  -- BE_CLASS normal
priorityToIoClass Background = 3  -- IDLE_CLASS
