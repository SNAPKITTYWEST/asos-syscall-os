/**
 * hello_asos.c
 * مثال بسيط - Hello World لـ ASOS
 * Simple Example - Hello World for ASOS
 *
 * Demonstrates basic intent submission and result inspection.
 *
 * Author: Ahmad Ali Parr
 * License: Sovereign Source
 */

#include "../libasos.h"
#include <stdio.h>
#include <string.h>

int main(void)
{
    printf("═══════════════════════════════════════════════════════\n");
    printf("  ASOS Hello World - مرحباً بالعالم\n");
    printf("  Agentic Syscall Operating System Example\n");
    printf("═══════════════════════════════════════════════════════\n\n");

    /* Initialize ASOS library */
    if (asos_init() < 0) {
        fprintf(stderr, "Failed to initialize ASOS\n");
        return 1;
    }

    /* Create a simple query state intent */
    asos_intent_t *intent = asos_intent_new(ASOS_INTENT_QUERY_STATE,
                                            ASOS_PRIORITY_NORMAL);
    if (!intent) {
        fprintf(stderr, "Failed to create intent\n");
        asos_cleanup();
        return 1;
    }

    /* Set goal: query system memory state */
    if (asos_intent_set_goal(intent, "query:resource=memory") < 0) {
        fprintf(stderr, "Failed to set goal\n");
        asos_intent_free(intent);
        asos_cleanup();
        return 1;
    }

    printf("Submitting intent to KAR...\n");
    printf("  Type: QUERY_STATE\n");
    printf("  Goal: query:resource=memory\n");
    printf("  Priority: NORMAL\n\n");

    /* Submit intent to kernel */
    asos_result_t *result = asos_submit_intent(intent);
    if (!result) {
        fprintf(stderr, "Failed to submit intent\n");
        asos_intent_free(intent);
        asos_cleanup();
        return 1;
    }

    /* Inspect result */
    int status = asos_result_status(result);
    uint64_t exec_time_ns = asos_result_execution_time_ns(result);

    printf("Result received from KAR:\n");
    printf("  Status: %d (%s)\n", status,
           status == 0 ? "Success" : asos_strerror(status));
    printf("  Execution time: %lu ns (%.3f µs)\n",
           exec_time_ns, exec_time_ns / 1000.0);

    /* Get WORM seal */
    uint8_t seal[32];
    if (asos_result_worm_seal(result, seal) == 0) {
        printf("  WORM seal: ");
        for (int i = 0; i < 8; i++)  /* Print first 8 bytes */
            printf("%02x", seal[i]);
        printf("...\n");
    }

    printf("\n");
    printf("═══════════════════════════════════════════════════════\n");
    printf("  Hello ASOS completed successfully!\n");
    printf("═══════════════════════════════════════════════════════\n");

    /* Cleanup */
    asos_result_free(result);
    asos_intent_free(intent);
    asos_cleanup();

    return 0;
}
