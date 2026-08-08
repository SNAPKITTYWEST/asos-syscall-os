/**
 * kar_dispatcher.c
 * موزع نوايا KAR - نقطة الدخول الرئيسية
 * KAR Intent Dispatcher - Main Entry Point
 *
 * Syscall 450: submit_system_intent()
 * This is the boundary between user space and Kernel Agent Runtime.
 *
 * Author: Ahmad Ali Parr
 * License: Sovereign Source
 */

#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/syscalls.h>
#include <linux/uaccess.h>
#include <linux/sched.h>
#include <linux/time.h>
#include <linux/ktime.h>

#include "intent_schema.h"
#include "ring_buffer.h"
#include "intent_router.h"

/* Global ring buffer (allocated at module init) */
static struct IntentRing *global_intent_ring = NULL;

/* ═══════════════════════════════════════════════════════════════
 * Trust Nonce Validation | التحقق من Nonce الثقة
 * ═══════════════════════════════════════════════════════════════ */

/**
 * validate_trust_nonce - Verify intent trust nonce
 * @intent: Intent to validate
 *
 * Returns: 0 if valid, negative error code if invalid
 *
 * NOTE: Phase 1 implementation is a stub. Phase 5 will implement
 * full Blake3 cryptographic verification.
 */
static int validate_trust_nonce(const struct SystemIntent *intent)
{
    /* TODO Phase 5: Implement Blake3 verification
     *
     * Expected: Blake3(intent_type || priority || goal_schema || timestamp)
     *
     * For now, just check that nonce is not all zeros (basic sanity)
     */
    int i;
    int all_zero = 1;

    for (i = 0; i < TRUST_NONCE_SIZE; i++) {
        if (intent->trust_nonce[i] != 0) {
            all_zero = 0;
            break;
        }
    }

    if (all_zero) {
        pr_warn("KAR Dispatcher: trust nonce is all zeros\n");
        return ETRUST_NONCE_FAIL;
    }

    return 0; /* Valid (stub) */
}

/* ═══════════════════════════════════════════════════════════════
 * Intent Sanitization | تطهير النية
 * ═══════════════════════════════════════════════════════════════ */

/**
 * sanitize_intent - Validate and sanitize intent structure
 * @intent: Intent to sanitize (will be modified in place)
 *
 * Returns: 0 if valid, negative error code if invalid
 *
 * Enforces:
 * - Valid intent_type
 * - Valid priority level
 * - Bounded payload size
 * - Non-null goal_schema
 * - Trust nonce validation
 */
static int sanitize_intent(struct SystemIntent *intent)
{
    /* Validate intent type */
    if (intent->intent_type < INTENT_ALLOCATE ||
        intent->intent_type > INTENT_SEAL_COMMIT) {
        pr_warn("KAR Dispatcher: invalid intent type %u\n", intent->intent_type);
        return EINVALID_INTENT;
    }

    /* Validate priority */
    if (intent->priority > PRIORITY_CRITICAL) {
        pr_warn("KAR Dispatcher: invalid priority %u (clamping to CRITICAL)\n",
                intent->priority);
        intent->priority = PRIORITY_CRITICAL;
    }

    /* Validate payload size */
    if (intent->payload_len > MAX_INTENT_PAYLOAD) {
        pr_warn("KAR Dispatcher: payload too large (%u > %u)\n",
                intent->payload_len, MAX_INTENT_PAYLOAD);
        return EINVALID_INTENT;
    }

    /* Ensure goal_schema is null-terminated (defensive) */
    intent->goal_schema[MAX_GOAL_SCHEMA - 1] = '\0';

    /* Validate trust nonce */
    return validate_trust_nonce(intent);
}

/* ═══════════════════════════════════════════════════════════════
 * Syscall 450: submit_system_intent | تقديم النية
 * ═══════════════════════════════════════════════════════════════ */

/**
 * sys_submit_system_intent - Submit intent to Kernel Agent Runtime
 * @user_intent_ptr: User-space pointer to SystemIntent structure
 *
 * Returns: 0 on success, negative error code on failure
 *
 * This is the main syscall entry point. User space applications call:
 *   syscall(450, &intent);
 *
 * Flow:
 * 1. Copy intent from user space (copy_from_user)
 * 2. Sanitize and validate intent structure
 * 3. Stamp with kernel metadata (PID, UID, timestamp)
 * 4. Submit to ring buffer
 * 5. (Phase 2+) Route to KAR for processing
 */
SYSCALL_DEFINE1(submit_system_intent, struct SystemIntent __user *, user_intent_ptr)
{
    struct SystemIntent intent;
    int ret;
    ktime_t now;

    /* Sanity check: user pointer must be non-null */
    if (!user_intent_ptr)
        return -EINVAL;

    /* Copy intent from user space */
    if (copy_from_user(&intent, user_intent_ptr, sizeof(intent)))
        return -EFAULT;

    pr_info("KAR Dispatcher: received intent type=%u priority=%u from PID=%d\n",
            intent.intent_type, intent.priority, current->pid);

    /* Sanitize and validate intent */
    ret = sanitize_intent(&intent);
    if (ret < 0) {
        pr_warn("KAR Dispatcher: intent sanitization failed, error=%d\n", ret);
        return ret;
    }

    /* Stamp intent with kernel metadata (prevent user forgery) */
    intent.source_pid = current->pid;
    intent.source_uid = current_uid().val;
    now = ktime_get();
    intent.timestamp_ns = ktime_to_ns(now);

    /* Submit to ring buffer */
    if (!global_intent_ring) {
        pr_err("KAR Dispatcher: intent ring not initialized!\n");
        return -EAGAIN;
    }

    ret = ring_buffer_submit(global_intent_ring, &intent);
    if (ret < 0) {
        pr_warn("KAR Dispatcher: ring buffer submit failed, error=%d\n", ret);
        return ret;
    }

    pr_debug("KAR Dispatcher: intent queued successfully\n");

    /* TODO Phase 2: Kick KAR worker thread to process intent */

    return 0; /* Success */
}

/* ═══════════════════════════════════════════════════════════════
 * Syscall Table Registration | تسجيل جدول الاستدعاء
 * ═══════════════════════════════════════════════════════════════ */

/**
 * NOTE: Registering custom syscalls requires kernel source modification
 * or dynamic syscall table patching (advanced).
 *
 * For Phase 1 testing, we'll use a character device ioctl() instead,
 * then migrate to true syscall 450 in Phase 2 after kernel rebuild.
 *
 * The syscall table entry would be:
 *   [450] = sys_submit_system_intent
 */

/* ═══════════════════════════════════════════════════════════════
 * Module Init/Exit | تهيئة/إنهاء الوحدة
 * ═══════════════════════════════════════════════════════════════ */

static int __init kar_dispatcher_init(void)
{
    int ret;
    struct RouterConfig router_config;

    pr_info("═══════════════════════════════════════════════════════\n");
    pr_info("  ASOS Kernel Agent Runtime (KAR) Dispatcher v2.0\n");
    pr_info("  نظام التشغيل الوكيل السيادي\n");
    pr_info("  Author: Ahmad Ali Parr\n");
    pr_info("═══════════════════════════════════════════════════════\n");

    /* Create global intent ring (256 slots) */
    global_intent_ring = ring_buffer_create(256);
    if (!global_intent_ring) {
        pr_err("KAR Dispatcher: failed to create intent ring\n");
        return -ENOMEM;
    }

    /* Initialize intent router with worker pool */
    router_config = (struct RouterConfig)DEFAULT_ROUTER_CONFIG;
    ret = router_init(global_intent_ring, &router_config);
    if (ret < 0) {
        pr_err("KAR Dispatcher: failed to initialize router, error=%d\n", ret);
        ring_buffer_destroy(global_intent_ring);
        global_intent_ring = NULL;
        return ret;
    }

    pr_info("KAR Dispatcher: initialized successfully\n");
    pr_info("KAR Dispatcher: syscall 450 ready for intents\n");
    pr_info("KAR Dispatcher: %u worker threads active\n", router_config.num_workers);

    return 0;
}

static void __exit kar_dispatcher_exit(void)
{
    pr_info("KAR Dispatcher: shutting down...\n");

    /* Shutdown router and worker threads */
    router_shutdown();

    /* Destroy intent ring */
    if (global_intent_ring) {
        ring_buffer_destroy(global_intent_ring);
        global_intent_ring = NULL;
    }

    pr_info("KAR Dispatcher: shutdown complete\n");
    pr_info("═══════════════════════════════════════════════════════\n");
}

module_init(kar_dispatcher_init);
module_exit(kar_dispatcher_exit);

MODULE_LICENSE("Proprietary");
MODULE_AUTHOR("Ahmad Ali Parr <ahmedparr93@gmail.com>");
MODULE_DESCRIPTION("ASOS KAR Intent Dispatcher - Syscall 450");
MODULE_VERSION("1.0.0");
