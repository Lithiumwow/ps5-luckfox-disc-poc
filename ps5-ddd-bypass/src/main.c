/*
 * ps5-ddd-bypass — Bypass the detachable disc drive (DDD) pairing
 * requirement on PS5 system software 7.00–13.60.
 *
 * The PS5's detachable BD drive must be "registered" (paired) via PSN
 * before the system will mount any disc media.  On jailbroken consoles
 * the PSN call is unreachable, so the drive shuts down and discs are
 * never read.
 *
 * This payload writes three .bss bytes in SceShellCore via
 * kernel_proc_copyin (data-only, no code patching):
 *
 *   1. Skip gate 1  — shutdownDdd() early-return flag.
 *   2. Skip gate 2  — DDD pairing-cancel handler flag (gate1 + 7).
 *   3. EMU flag     — dddPairingEmu() success flag   (gate1 + 1).
 *   4–5. (optional) — two pairing UI .bss dismiss flags (register prompt +
 *                    confirmation; per-FW dismiss_bss / dismiss_bss2; 0 until RE).
 *
 * The payload auto-detects firmware by checking a signature string at
 * a per-version VA in SceShellCore, then applies the correct offsets.
 *
 * Build:
 *   make PS5_PAYLOAD_SDK=/path/to/ps5-payload-sdk
 */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include <errno.h>
#include <stdbool.h>
#include <stdlib.h>
#include <sys/types.h>
#include <sys/sysctl.h>
#include <sys/user.h>
#include <ps5/kernel.h>
#include <ps5/mdbg.h>

#define SC_ENTRY_OFF    0x80ULL
#define SC_SIG_LEN      16

static const uint8_t expected_sig[SC_SIG_LEN] = {
    '[', 'D', 'D', 'D', ']', ' ', 'T', 'h',
    'e', ' ', 'D', 'D', 'D', ' ', 's', 'h'
};

struct fw_entry {
    const char *version;
    uint64_t    sig_va;
    uint64_t    gate1;
    uint64_t    dismiss_bss;  /* register prompt modal */
    uint64_t    dismiss_bss2; /* secondary pairing UI (e.g. confirmation) */
};

static const struct fw_entry fw_table[] = {
    /* dismiss_bss/dismiss_bss2 = gate1+2/+3 modal dismiss candidates; +8/+9 failed 9.60 HW */
    /* 7.x */
    { "7.00",  0x1B09431, 0x1DAA1A9, 0x1DAA1AB, 0x1DAA1AC },
    { "7.01",  0x1B09941, 0x1DAA1A9, 0x1DAA1AB, 0x1DAA1AC },
    { "7.20",  0x1B09215, 0x1DAA1A9, 0x1DAA1AB, 0x1DAA1AC },
    { "7.40",  0x1B15FFC, 0x1DB61A9, 0x1DB61AB, 0x1DB61AC },
    { "7.60",  0x1B1A3A7, 0x1DBA1A9, 0x1DBA1AB, 0x1DBA1AC },
    { "7.61",  0x1B1A703, 0x1DBA1A9, 0x1DBA1AB, 0x1DBA1AC },
    /* 8.x */
    { "8.00",  0x1B81210, 0x1E324D9, 0x1E324DB, 0x1E324DC },
    { "8.20",  0x1B8EFD9, 0x1E3E4D9, 0x1E3E4DB, 0x1E3E4DC },
    { "8.40",  0x1B8E90E, 0x1E3E4D9, 0x1E3E4DB, 0x1E3E4DC },
    { "8.60",  0x1B92E52, 0x1E424D9, 0x1E424DB, 0x1E424DC },
    /* 9.x */
    { "9.00",  0x1B9FD5D, 0x1F07ECB, 0x1F07ECD, 0x1F07ECE },
    { "9.20",  0x1B9FAF2, 0x1F07ECB, 0x1F07ECD, 0x1F07ECE },
    { "9.40",  0x1BA0192, 0x1F07ECB, 0x1F07ECD, 0x1F07ECE },
    { "9.60",  0x1BA8B55, 0x1F13EEB, 0x1F13EED, 0x1F13EEE },
    /* 10.x */
    { "10.00", 0x1BA865F, 0x1F1385D, 0x1F1385F, 0x1F13860 },
    { "10.01", 0x1BA83A9, 0x1F1385D, 0x1F1385F, 0x1F13860 },
    { "10.20", 0x1BACCDB, 0x1F1B86D, 0x1F1B86F, 0x1F1B870 },
    { "10.40", 0x1BACF9D, 0x1F1B89D, 0x1F1B89F, 0x1F1B8A0 },
    { "10.60", 0x1BB1272, 0x1F1F89D, 0x1F1F89F, 0x1F1F8A0 },
    /* 11.x */
    { "11.00", 0x1C3565C, 0x1FAFEEF, 0x1FAFEF1, 0x1FAFEF2 },
    { "11.20", 0x1C35A63, 0x1FB3EEF, 0x1FB3EF1, 0x1FB3EF2 },
    { "11.40", 0x1C3592F, 0x1FB3EEF, 0x1FB3EF1, 0x1FB3EF2 },
    { "11.60", 0x1C3E7BB, 0x1FBBEEF, 0x1FBBEF1, 0x1FBBEF2 },
    /* 12.x */
    { "12.00", 0x1C56C52, 0x1FD804F, 0x1FD8051, 0x1FD8052 },
    { "12.02", 0x1C56FF4, 0x1FD804F, 0x1FD8051, 0x1FD8052 },
    { "12.20", 0x1C56D9E, 0x1FD804F, 0x1FD8051, 0x1FD8052 },
    { "12.40", 0x1C56EE7, 0x1FD804F, 0x1FD8051, 0x1FD8052 },
    { "12.60", 0x1C5FF95, 0x1FE008F, 0x1FE0091, 0x1FE0092 },
    { "12.70", 0x1C5FEA1, 0x1FE008F, 0x1FE0091, 0x1FE0092 },
    /* 13.x */
    { "13.00", 0x1D58BFE, 0x20E811F, 0x20E8121, 0x20E8122 },
    { "13.20", 0x1D61847, 0x20F411F, 0x20F4121, 0x20F4122 },
    { "13.60", 0x1D61930, 0x20F411F, 0x20F4121, 0x20F4122 },
};

#define FW_TABLE_SIZE (sizeof(fw_table) / sizeof(fw_table[0]))

#ifndef LUCKFOX_NO_SUCCESS_TOAST
typedef struct notify_request {
    char useless[45];
    char message[3075];
} notify_request_t;

int sceKernelSendNotificationRequest(int, notify_request_t *, size_t, int);

static void
notify(const char *msg)
{
    notify_request_t req;
    bzero(&req, sizeof(req));
    strncpy(req.message, msg, sizeof(req.message) - 1);
    sceKernelSendNotificationRequest(0, &req, sizeof(req), 0);
}
#endif

static int
find_shellcore_pid(pid_t *out)
{
    int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PROC, 0};
    size_t sz = 0;

    if (sysctl(mib, 4, NULL, &sz, NULL, 0) != 0 || sz == 0 || sz > 16u << 20)
        return -1;

    char *buf = malloc(sz);
    if (!buf)
        return -1;
    if (sysctl(mib, 4, buf, &sz, NULL, 0) != 0) {
        free(buf);
        return -1;
    }

    pid_t found = -1;
    size_t off = 0;
    while (off + sizeof(struct kinfo_proc) <= sz) {
        struct kinfo_proc *p = (struct kinfo_proc *)(void *)(buf + off);
        size_t rec = p->ki_structsize > 0 ? (size_t)p->ki_structsize : 0;
        if (rec < offsetof(struct kinfo_proc, ki_comm) + sizeof(p->ki_comm) ||
            rec > sz - off)
            break;
        off += rec;
        if (p->ki_pid > 0 &&
            strncmp(p->ki_comm, "SceShellCore", sizeof(p->ki_comm)) == 0) {
            if (found != -1) { free(buf); return -2; }
            found = p->ki_pid;
        }
    }
    free(buf);
    if (found == -1) return -1;
    *out = found;
    return 0;
}

static int
set_byte_val(pid_t pid, uintptr_t addr, const char *label, uint8_t val)
{
    uint8_t cur = 0xFF;
    mdbg_copyout(pid, (intptr_t)addr, &cur, 1);
    if (cur == val) {
        printf("  %s: already 0x%02x\n", label, val);
        return 0;
    }

    if (kernel_proc_copyin(pid, &val, (intptr_t)addr, 1) != 0) {
        printf("  %s: WRITE FAILED\n", label);
        return -1;
    }

    uint8_t rb = 0xFF;
    mdbg_copyout(pid, (intptr_t)addr, &rb, 1);
    if (rb != val) {
        printf("  %s: readback mismatch (0x%02x)\n", label, rb);
        return -1;
    }

    printf("  %s: OK (0x%02x)\n", label, val);
    return 0;
}

#ifndef DISMISS_PROBE_ONLY
static int
set_byte(pid_t pid, uintptr_t addr, const char *label)
{
    return set_byte_val(pid, addr, label, 0x01);
}
#endif

#if !defined(DISMISS_BYPASS_ONLY) && !defined(DISMISS_PROBE_ONLY)
/* Same kernel_proc_copyin path as the three bypass gates (Gl0ttis style). */
static int
apply_dialog_auto_dismiss(pid_t pid, uintptr_t mb, const struct fw_entry *fw)
{
    int err = 0;

    if (!fw)
        return 0;
#if defined(DISMISS_DEV_SINGLE_SLOT)
    if (fw->gate1 != 0) {
        char lbl[72];
        snprintf(lbl, sizeof(lbl), "DEV single gate1+%d (only dismiss try)",
                 DISMISS_DEV_SINGLE_SLOT);
        err |= set_byte(pid, mb + fw->gate1 + DISMISS_DEV_SINGLE_SLOT, lbl);
    }
#elif defined(DISMISS_DEV_SLOT1) && defined(DISMISS_DEV_SLOT2)
    if (fw->gate1 != 0) {
        err |= set_byte(pid, mb + fw->gate1 + DISMISS_DEV_SLOT1,
                        "dev auto-dismiss (1/2)");
        err |= set_byte(pid, mb + fw->gate1 + DISMISS_DEV_SLOT2,
                        "dev auto-dismiss (2/2)");
    }
#else
    if (fw->dismiss_bss != 0)
        err |= set_byte(pid, mb + fw->dismiss_bss,
                        "auto-dismiss pairing dialog (1/2)");
    if (fw->dismiss_bss2 != 0)
        err |= set_byte(pid, mb + fw->dismiss_bss2,
                        "auto-dismiss pairing dialog (2/2)");
#endif
#ifdef LUCKFOX_DISMISS_WIDE
    if (fw->gate1 != 0) {
        err |= set_byte(pid, mb + fw->gate1 + 10,
                        "auto-dismiss pairing dialog (3/4)");
        err |= set_byte(pid, mb + fw->gate1 + 11,
                        "auto-dismiss pairing dialog (4/4)");
    }
#endif
    return err != 0 ? -1 : 0;
}
#endif /* !DISMISS_BYPASS_ONLY && !DISMISS_PROBE_ONLY */

static const struct fw_entry *
detect_firmware(pid_t pid, uintptr_t mb)
{
    for (size_t i = 0; i < FW_TABLE_SIZE; i++) {
        const struct fw_entry *fw = &fw_table[i];
        if (fw->sig_va == 0)
            continue;

        uint8_t sig[SC_SIG_LEN];
        memset(sig, 0, sizeof(sig));
        if (mdbg_copyout(pid, (intptr_t)(mb + fw->sig_va),
                         sig, sizeof(sig)) != 0)
            continue;
        if (memcmp(sig, expected_sig, SC_SIG_LEN) == 0)
            return fw;
    }
    return NULL;
}

int
main(void)
{
    puts("ps5-ddd-bypass v" VERSION);

    pid_t pid = -1;
    if (find_shellcore_pid(&pid) != 0) {
        puts("ABORT: SceShellCore not found");
        return 1;
    }
    printf("SceShellCore pid=%d\n", (int)pid);

    intptr_t mb = kernel_dynlib_mapbase_addr(pid, 0);
    intptr_t entry = kernel_dynlib_entry_addr(pid, 0);
    if (mb <= 0 || entry != mb + (intptr_t)SC_ENTRY_OFF) {
        printf("ABORT: mapbase validation (mb=0x%llx entry=0x%llx)\n",
               (unsigned long long)(uintptr_t)mb,
               (unsigned long long)(uintptr_t)entry);
        return 1;
    }
    printf("mapbase=0x%llx\n", (unsigned long long)(uintptr_t)mb);

    const struct fw_entry *fw = detect_firmware(pid, (uintptr_t)mb);
    if (!fw) {
        puts("ABORT: firmware not recognized (unsupported version?)");
        return 1;
    }
    printf("firmware %s detected\n\n", fw->version);

#ifdef DISMISS_PROBE_ONLY
#ifndef PROBE_WRITE_VAL
#define PROBE_WRITE_VAL 0x01
#endif
    {
        int perror = 0;
        char lbl[96];
#if defined(DISMISS_PROBE_PAIR_A) && defined(DISMISS_PROBE_PAIR_B)
        snprintf(lbl, sizeof(lbl), "PROBE gate1+%d (0x%02x)",
                 DISMISS_PROBE_PAIR_A, (unsigned)PROBE_WRITE_VAL);
        perror |= set_byte_val(pid,
            (uintptr_t)mb + fw->gate1 + DISMISS_PROBE_PAIR_A, lbl, PROBE_WRITE_VAL);
        snprintf(lbl, sizeof(lbl), "PROBE gate1+%d (0x%02x)",
                 DISMISS_PROBE_PAIR_B, (unsigned)PROBE_WRITE_VAL);
        perror |= set_byte_val(pid,
            (uintptr_t)mb + fw->gate1 + DISMISS_PROBE_PAIR_B, lbl, PROBE_WRITE_VAL);
        printf("\n=== DISMISS PROBE pair +%d,+%d val=0x%02x ===\n",
               DISMISS_PROBE_PAIR_A, DISMISS_PROBE_PAIR_B,
               (unsigned)PROBE_WRITE_VAL);
#elif defined(DISMISS_DEV_SINGLE_SLOT)
        snprintf(lbl, sizeof(lbl), "PROBE gate1+%d (0x%02x)",
                 DISMISS_DEV_SINGLE_SLOT, (unsigned)PROBE_WRITE_VAL);
        perror = set_byte_val(pid,
            (uintptr_t)mb + fw->gate1 + DISMISS_DEV_SINGLE_SLOT, lbl,
            PROBE_WRITE_VAL);
        printf("\n=== DISMISS PROBE slot %d val=0x%02x ===\n",
               DISMISS_DEV_SINGLE_SLOT, (unsigned)PROBE_WRITE_VAL);
#else
#error DISMISS_PROBE_ONLY needs DISMISS_DEV_SINGLE_SLOT or DISMISS_PROBE_PAIR_A/B
#endif
        puts(perror ? "PROBE FAILED" : "PROBE OK — check both pairing OK screens");
        return perror ? 1 : 0;
    }
#endif

#ifndef DISMISS_PROBE_ONLY
    uint64_t gate1 = fw->gate1;
    uint64_t emu   = gate1 + 1;
    uint64_t gate2 = gate1 + 7;

    int err = 0;
    /* EMU before shutdown gate — pairing check may run while modal is up */
    err |= set_byte(pid, (uintptr_t)mb + emu,   "EMU flag (pairing emulation)");
    err |= set_byte(pid, (uintptr_t)mb + gate1, "skip gate 1 (shutdownDdd)");
    err |= set_byte(pid, (uintptr_t)mb + gate2, "skip gate 2 (pairing cancel)");

    if (err) {
        puts("\nFAILED: one or more writes did not succeed");
        return 1;
    }

#ifndef DISMISS_BYPASS_ONLY
    if (apply_dialog_auto_dismiss(pid, (uintptr_t)mb, fw) != 0)
        err = 1;

    /* Second pass: full-screen pairing modals often appear after gate writes */
    if ((fw->dismiss_bss != 0 || fw->dismiss_bss2 != 0) && !err)
        err |= apply_dialog_auto_dismiss(pid, (uintptr_t)mb, fw);
#endif

    puts("\nSUCCESS: DDD bypass active");
    if ((fw->dismiss_bss != 0 || fw->dismiss_bss2 != 0) && !err)
        puts("Pairing UI auto-dismiss attempted (both slots when configured).");
    else
        puts("Dismiss both pairing prompts on PS5 (Cross) to mount the disc.");
#ifndef LUCKFOX_NO_SUCCESS_TOAST
    notify("DDD bypass: active");
#endif
    return err ? 1 : 0;
#else
    return 0;
#endif /* !DISMISS_PROBE_ONLY */
}
