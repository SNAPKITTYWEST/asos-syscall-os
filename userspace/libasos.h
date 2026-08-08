/**
 * libasos.h
 * مكتبة المستخدم ASOS - واجهة برمجة التطبيقات العامة
 * ASOS Userspace Library - Public API
 *
 * This is the main API that applications use to submit intents
 * to the Kernel Agent Runtime (KAR).
 *
 * Author: Ahmad Ali Parr
 * License: Sovereign Source
 */

#ifndef LIBASOS_H
#define LIBASOS_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ═══════════════════════════════════════════════════════════════
 * Intent Types | أنواع النوايا
 * ═══════════════════════════════════════════════════════════════ */

typedef enum {
    ASOS_INTENT_ALLOCATE    = 0x01,
    ASOS_INTENT_IO_READ     = 0x02,
    ASOS_INTENT_IO_WRITE    = 0x03,
    ASOS_INTENT_NET_SEND    = 0x04,
    ASOS_INTENT_NET_RECV    = 0x05,
    ASOS_INTENT_COMPUTE     = 0x06,
    ASOS_INTENT_QUERY_STATE = 0x07,
    ASOS_INTENT_SEAL_COMMIT = 0x08,
} asos_intent_type_t;

typedef enum {
    ASOS_PRIORITY_BACKGROUND = 0,
    ASOS_PRIORITY_NORMAL     = 1,
    ASOS_PRIORITY_HIGH       = 2,
    ASOS_PRIORITY_CRITICAL   = 3,
} asos_priority_t;

/* ═══════════════════════════════════════════════════════════════
 * Intent Builder API | واجهة بناء النوايا
 * ═══════════════════════════════════════════════════════════════ */

/**
 * asos_intent_t - Opaque intent handle
 *
 * Created by asos_intent_new(), submitted by asos_submit_intent().
 */
typedef struct asos_intent asos_intent_t;

/**
 * asos_result_t - Opaque result handle
 *
 * Returned by asos_submit_intent(), queried by asos_result_*().
 */
typedef struct asos_result asos_result_t;

/**
 * asos_intent_new - Create new intent
 * @type: Intent type (ASOS_INTENT_*)
 * @priority: Execution priority (ASOS_PRIORITY_*)
 *
 * Returns: Intent handle on success, NULL on failure
 *
 * Example:
 *   asos_intent_t *intent = asos_intent_new(ASOS_INTENT_IO_WRITE,
 *                                            ASOS_PRIORITY_NORMAL);
 */
asos_intent_t *asos_intent_new(asos_intent_type_t type,
                                asos_priority_t priority);

/**
 * asos_intent_set_goal - Set goal schema string
 * @intent: Intent handle
 * @goal: Goal description (max 1023 chars, null-terminated)
 *
 * Returns: 0 on success, negative on error
 *
 * Example:
 *   asos_intent_set_goal(intent, "persist:durability=WORM,replication=3");
 */
int asos_intent_set_goal(asos_intent_t *intent, const char *goal);

/**
 * asos_intent_set_payload - Set payload data
 * @intent: Intent handle
 * @data: Payload buffer
 * @len: Payload length (max 16KB)
 *
 * Returns: 0 on success, negative on error
 */
int asos_intent_set_payload(asos_intent_t *intent,
                             const void *data, size_t len);

/**
 * asos_intent_free - Free intent handle
 * @intent: Intent to free
 */
void asos_intent_free(asos_intent_t *intent);

/* ═══════════════════════════════════════════════════════════════
 * Intent Submission | تقديم النوايا
 * ═══════════════════════════════════════════════════════════════ */

/**
 * asos_submit_intent - Submit intent to KAR
 * @intent: Intent to submit
 *
 * Returns: Result handle on success, NULL on failure
 *
 * This is the main submission API. Blocks until KAR processes
 * the intent and returns a result.
 *
 * Example:
 *   asos_result_t *result = asos_submit_intent(intent);
 *   if (result) {
 *       int status = asos_result_status(result);
 *       if (status == 0) {
 *           printf("Success!\n");
 *       }
 *       asos_result_free(result);
 *   }
 */
asos_result_t *asos_submit_intent(asos_intent_t *intent);

/**
 * asos_submit_intent_async - Submit intent asynchronously
 * @intent: Intent to submit
 * @callback: Callback function (called when result ready)
 * @user_data: User data passed to callback
 *
 * Returns: 0 on success, negative on error
 *
 * Non-blocking submission. Callback invoked from background thread.
 */
typedef void (*asos_callback_t)(asos_result_t *result, void *user_data);
int asos_submit_intent_async(asos_intent_t *intent,
                              asos_callback_t callback,
                              void *user_data);

/* ═══════════════════════════════════════════════════════════════
 * Result Inspection | فحص النتائج
 * ═══════════════════════════════════════════════════════════════ */

/**
 * asos_result_status - Get execution status
 * @result: Result handle
 *
 * Returns: 0 on success, negative error code on failure
 */
int asos_result_status(const asos_result_t *result);

/**
 * asos_result_bytes_transferred - Get bytes transferred
 * @result: Result handle
 *
 * Returns: Number of bytes transferred (I/O operations)
 */
size_t asos_result_bytes_transferred(const asos_result_t *result);

/**
 * asos_result_execution_time_ns - Get execution time
 * @result: Result handle
 *
 * Returns: Execution time in nanoseconds
 */
uint64_t asos_result_execution_time_ns(const asos_result_t *result);

/**
 * asos_result_worm_seal - Get WORM seal hash
 * @result: Result handle
 * @seal_out: Output buffer (32 bytes)
 *
 * Returns: 0 on success, negative on error
 *
 * Copies the 32-byte Blake3 WORM seal to seal_out.
 */
int asos_result_worm_seal(const asos_result_t *result, uint8_t *seal_out);

/**
 * asos_result_free - Free result handle
 * @result: Result to free
 */
void asos_result_free(asos_result_t *result);

/* ═══════════════════════════════════════════════════════════════
 * Error Codes | أكواد الأخطاء
 * ═══════════════════════════════════════════════════════════════ */

#define ASOS_EINVALID_INTENT    (-1000)
#define ASOS_ETRUST_NONCE_FAIL  (-1001)
#define ASOS_EKAR_POLICY_REJECT (-1002)
#define ASOS_EKAR_NO_AGENT      (-1003)
#define ASOS_EKAR_TIMEOUT       (-1004)
#define ASOS_EWORM_SEAL_FAIL    (-1005)

/**
 * asos_strerror - Get error string
 * @errnum: Error code (negative)
 *
 * Returns: Human-readable error description
 */
const char *asos_strerror(int errnum);

/* ═══════════════════════════════════════════════════════════════
 * Library Initialization | تهيئة المكتبة
 * ═══════════════════════════════════════════════════════════════ */

/**
 * asos_init - Initialize ASOS library
 *
 * Returns: 0 on success, negative on error
 *
 * Call once per process before using any other ASOS functions.
 */
int asos_init(void);

/**
 * asos_cleanup - Cleanup ASOS library
 *
 * Call once per process before exit.
 */
void asos_cleanup(void);

#ifdef __cplusplus
}
#endif

#endif /* LIBASOS_H */
