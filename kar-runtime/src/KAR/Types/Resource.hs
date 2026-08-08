{-# LANGUAGE DeriveGeneric #-}

{-|
Module      : KAR.Types.Resource
Description : System resource types
Copyright   : (c) Ahmad Ali Parr, 2026
License     : Proprietary
Maintainer  : ahmedparr93@gmail.com

System resource state and constraint types.
-}

module KAR.Types.Resource
    ( SystemResources(..)
    , ResourceConstraints(..)
    , MemoryState(..)
    , CpuState(..)
    , ThermalState(..)
    , checkConstraints
    , remainingMemory
    , remainingCpu
    ) where

import Data.Word (Word64, Word32)
import GHC.Generics (Generic)

-- | Current system resource state
data SystemResources = SystemResources
    { memoryState  :: !MemoryState
    , cpuState     :: !CpuState
    , thermalState :: !ThermalState
    } deriving (Eq, Show, Generic)

-- | Resource constraints for intent execution
data ResourceConstraints = ResourceConstraints
    { maxMemoryBytes :: !Word64   -- ^ Max memory consumption
    , maxCpuShares   :: !Word32   -- ^ Max CPU shares
    , maxTempCelsius :: !Word32   -- ^ Max thermal threshold
    } deriving (Eq, Show, Generic)

-- | Memory subsystem state
data MemoryState = MemoryState
    { totalMemory     :: !Word64   -- ^ Total system memory (bytes)
    , usedMemory      :: !Word64   -- ^ Currently used (bytes)
    , cachedMemory    :: !Word64   -- ^ Cached (reclaimable)
    , swapUsed        :: !Word64   -- ^ Swap usage (bytes)
    } deriving (Eq, Show, Generic)

-- | CPU subsystem state
data CpuState = CpuState
    { cpuCount        :: !Word32   -- ^ Number of CPU cores
    , cpuLoad         :: !Double   -- ^ Load average (0.0-1.0 per core)
    , activeTasks     :: !Word32   -- ^ Number of active tasks
    } deriving (Eq, Show, Generic)

-- | Thermal subsystem state
data ThermalState = ThermalState
    { currentTempC    :: !Word32   -- ^ Current temperature (Celsius)
    , criticalTempC   :: !Word32   -- ^ Critical threshold
    , fanSpeedPercent :: !Word32   -- ^ Fan speed (0-100%)
    } deriving (Eq, Show, Generic)

-- | Check if resource constraints are satisfied
checkConstraints :: SystemResources -> ResourceConstraints -> Bool
checkConstraints sys constraints =
    let memOk = usedMemory (memoryState sys) + maxMemoryBytes constraints
                <= totalMemory (memoryState sys)
        cpuOk = activeTasks (cpuState sys) < cpuCount (cpuState sys) * 4
        tempOk = currentTempC (thermalState sys) < maxTempCelsius constraints
    in memOk && cpuOk && tempOk

-- | Calculate remaining available memory
remainingMemory :: MemoryState -> Word64
remainingMemory MemoryState{..} =
    totalMemory - usedMemory + cachedMemory

-- | Calculate remaining CPU capacity (0.0 = full, 1.0 = idle)
remainingCpu :: CpuState -> Double
remainingCpu CpuState{..} =
    max 0.0 (1.0 - cpuLoad)
