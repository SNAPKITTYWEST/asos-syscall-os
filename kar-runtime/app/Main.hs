{-|
Main entry point for KAR policy engine standalone executable.
For testing the Haskell runtime without kernel integration.
-}

module Main (main) where

import KAR.PolicyEngine
import KAR.Types.Intent
import KAR.Types.Resource
import qualified Data.ByteString as BS
import qualified Data.Text as T

-- | Example intent for testing
testIntent :: Intent
testIntent = Intent
    { intentType = IOWrite
    , intentPriority = Normal
    , intentFlags = 0
    , payloadLen = 4096
    , goalSchema = GoalSchema "persist:durability=WORM,replication=3"
    , payloadData = Just (BS.replicate 4096 0x41)  -- 4KB of 'A'
    , trustNonce = TrustNonce (BS.replicate 32 0x00)  -- Stub nonce
    , timestampNs = 1234567890
    , sourcePid = 1000
    , sourceUid = 1000
    }

-- | Example system resources
testResources :: SystemResources
testResources = SystemResources
    { memoryState = MemoryState
        { totalMemory = 16 * 1024 * 1024 * 1024  -- 16GB
        , usedMemory = 8 * 1024 * 1024 * 1024    -- 8GB used
        , cachedMemory = 2 * 1024 * 1024 * 1024  -- 2GB cached
        , swapUsed = 0
        }
    , cpuState = CpuState
        { cpuCount = 8
        , cpuLoad = 0.5  -- 50% load
        , activeTasks = 4
        }
    , thermalState = ThermalState
        { currentTempC = 60
        , criticalTempC = 90
        , fanSpeedPercent = 50
        }
    }

main :: IO ()
main = do
    putStrLn "═══════════════════════════════════════════════════════"
    putStrLn "  KAR Policy Engine - Standalone Test"
    putStrLn "  نظام تقييم السياسات"
    putStrLn "═══════════════════════════════════════════════════════"
    putStrLn ""

    -- Create policy context
    let ctx = defaultPolicyContext testResources

    -- Evaluate test intent
    let decision = evaluateIntent ctx testIntent

    -- Print result
    putStrLn "Intent:"
    putStrLn $ "  Type: " ++ show (intentType testIntent)
    putStrLn $ "  Priority: " ++ show (intentPriority testIntent)
    putStrLn $ "  Payload: " ++ show (payloadLen testIntent) ++ " bytes"
    putStrLn ""

    putStrLn "Decision:"
    putStrLn $ "  Outcome: " ++ show (decisionOutcome decision)
    putStrLn $ "  Trust Verified: " ++ show (trustVerified decision)
    putStrLn $ "  Estimated Cost: " ++ show (estimatedCostNs decision) ++ " ns"
    putStrLn $ "  Reason: " ++ T.unpack (policyReason decision)
    putStrLn ""

    putStrLn "═══════════════════════════════════════════════════════"
