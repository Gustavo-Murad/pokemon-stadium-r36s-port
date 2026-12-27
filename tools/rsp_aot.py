#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# rsp_aot.py - turns an RSP microcode (an IMEM image) into C that runs it natively, for Kyujo's rsp_cpu.c (port RG52/R36H).
#
# The generated file is #included INSIDE rsp_cpu.c, so it uses the interpreter's own state (R, sClockBase) and helpers (ld*/st*,
# vload, vstore, vector_op, cop0_read/cop0_write): every instruction does exactly what the interpreter does, only without the
# fetch/decode/switch per instruction. Same rules as host_rsp_run_inner:
#   - steps counted per instruction (DPC_CLOCK = sClockBase + steps);
#   - mfc0 SP_STATUS outside a delay slot is a yield point (same answer twice with no COP0 write in between -> suspend, R.pc on it);
#   - a branch in a delay slot is refused; BREAK ends the task;
#   - a DMA into IMEM that changes the program, or a jump outside it, hands the rest of the task back to the interpreter.
#
# usage: rsp_aot.py out.inc name:image.bin:lo:hi [name:image.bin:lo:hi ...]
#   image.bin = 4096-byte IMEM image (or shorter; offset 0 = IMEM 0); [lo, hi) = the range of IMEM that is code and is checked.
import sys

def s16(x): return x - 0x10000 if x & 0x8000 else x

def gen_program(name, img, lo, hi):
    words = {}
    for a in range(lo, hi, 4):
        words[a] = int.from_bytes(img[a:a + 4], 'big')
    out = []
    E = out.append
    def lab(a): return "L_%s_%03X" % (name, a)
    def in_range(a): return lo <= a < hi

    def jump_to(expr_or_addr, indent="    "):
        if isinstance(expr_or_addr, int):
            a = expr_or_addr & 0xFFC
            if in_range(a): return indent + "goto %s;" % lab(a)
            return indent + "{ pc = 0x%03Xu; goto dispatch; }" % a
        return indent + "{ pc = %s; goto dispatch; }" % expr_or_addr

    # Branch decoding: returns (cond_c, target_int_or_expr, link_c) or None
    def branch_of(a, w):
        op, rs, rt, rd = w >> 26, (w >> 21) & 31, (w >> 16) & 31, (w >> 11) & 31
        simm = s16(w & 0xFFFF)
        rel = (a + 4 + (simm << 2)) & 0xFFC
        G = lambda r: "0u" if r == 0 else "R.gpr[%d]" % r
        if op == 0 and (w & 63) == 8: return ("1", "(%s & 0xFFCu)" % G(rs), None)
        if op == 0 and (w & 63) == 9: return ("1", "(%s & 0xFFCu)" % G(rs), (rd, (a + 8) & 0xFFF))
        if op == 1:
            if rt == 0: return ("((int32_t)%s < 0)" % G(rs), rel, None)
            if rt == 1: return ("((int32_t)%s >= 0)" % G(rs), rel, None)
            if rt == 16: return ("((int32_t)%s < 0)" % G(rs), rel, (31, (a + 8) & 0xFFF))
            if rt == 17: return ("((int32_t)%s >= 0)" % G(rs), rel, (31, (a + 8) & 0xFFF))
            return None
        if op == 2: return ("1", (w << 2) & 0xFFC, None)
        if op == 3: return ("1", (w << 2) & 0xFFC, (31, (a + 8) & 0xFFF))
        if op == 4: return ("(%s == %s)" % (G(rs), G(rt)), rel, None)
        if op == 5: return ("(%s != %s)" % (G(rs), G(rt)), rel, None)
        if op == 6: return ("((int32_t)%s <= 0)" % G(rs), rel, None)
        if op == 7: return ("((int32_t)%s > 0)" % G(rs), rel, None)
        return None

    # Code of one non-branch instruction. `resume_pc` is the C expression of where the task continues after it (for a hand-back).
    def body(a, w, in_delay, resume_pc):
        op, rs, rt, rd, sh = w >> 26, (w >> 21) & 31, (w >> 16) & 31, (w >> 11) & 31, (w >> 6) & 31
        simm = s16(w & 0xFFFF); uimm = w & 0xFFFF
        G = lambda r: "0u" if r == 0 else "R.gpr[%d]" % r
        def setr(r, expr): return "" if r == 0 else "R.gpr[%d] = %s;" % (r, expr)
        ea = "(%s + 0x%08Xu)" % (G(rs), simm & 0xFFFFFFFF)
        unsup = 'rsp_unsupported("instruction (native microcode)", 0x%03Xu, 0x%08Xu);' % (a, w)
        if op == 0:
            f = w & 63
            if f == 0: return setr(rd, "%s << %d" % (G(rt), sh))
            if f == 2: return setr(rd, "%s >> %d" % (G(rt), sh))
            if f == 3: return setr(rd, "(uint32_t)((int32_t)%s >> %d)" % (G(rt), sh))
            if f == 4: return setr(rd, "%s << (%s & 31)" % (G(rt), G(rs)))
            if f == 6: return setr(rd, "%s >> (%s & 31)" % (G(rt), G(rs)))
            if f == 7: return setr(rd, "(uint32_t)((int32_t)%s >> (%s & 31))" % (G(rt), G(rs)))
            if f == 13: return "BREAK"
            if f in (32, 33): return setr(rd, "%s + %s" % (G(rs), G(rt)))
            if f in (34, 35): return setr(rd, "%s - %s" % (G(rs), G(rt)))
            if f == 36: return setr(rd, "%s & %s" % (G(rs), G(rt)))
            if f == 37: return setr(rd, "%s | %s" % (G(rs), G(rt)))
            if f == 38: return setr(rd, "%s ^ %s" % (G(rs), G(rt)))
            if f == 39: return setr(rd, "~(%s | %s)" % (G(rs), G(rt)))
            if f == 42: return setr(rd, "(uint32_t)((int32_t)%s < (int32_t)%s)" % (G(rs), G(rt)))
            if f == 43: return setr(rd, "(uint32_t)(%s < %s)" % (G(rs), G(rt)))
            return unsup
        if op in (8, 9): return setr(rt, "%s + 0x%08Xu" % (G(rs), simm & 0xFFFFFFFF))
        if op == 13: return setr(rt, "%s | 0x%04Xu" % (G(rs), uimm))
        if op == 14: return setr(rt, "%s ^ 0x%04Xu" % (G(rs), uimm))
        if op == 10: return setr(rt, "(uint32_t)((int32_t)%s < %d)" % (G(rs), simm))
        if op == 11: return setr(rt, "(uint32_t)(%s < 0x%08Xu)" % (G(rs), simm & 0xFFFFFFFF))
        if op == 12: return setr(rt, "%s & 0x%04Xu" % (G(rs), uimm))
        if op == 15: return setr(rt, "0x%08Xu" % ((uimm << 16) & 0xFFFFFFFF))
        if op == 16:
            if rs == 0:  # MFC0
                s = ""
                if rd == 4 and not in_delay:
                    s += ("if (R.poll_valid && R.status == R.poll_value) { R.yielded = 1; R.steps = 0; sClockBase += steps - 1; "
                          "R.pc = 0x%03Xu; return (unsigned int)(steps - 1); } R.poll_valid = 1; R.poll_value = R.status; " % a)
                s += "R.steps = steps; { uint32_t v_ = cop0_read(%d, 0x%03Xu, 0x%08Xu); %s }" % (rd, a, w, setr(rt, "v_") or "(void)v_;")
                return s
            if rs == 4:  # MTC0
                s = "R.poll_valid = 0; "
                if rd in (2, 3):
                    s += ("{ int to_imem_ = (R.mem_addr & 0x1000) != 0; cop0_write(%d, %s, 0x%03Xu, 0x%08Xu); "
                          "if (to_imem_ && memcmp(R.imem + 0x%03X, aot_%s_text, sizeof aot_%s_text)) { aot_stat_handback++; "
                          "R.pc = %s; sClockBase += steps; R.steps = 0; R.aot = 0; return (unsigned int)steps + host_rsp_run_inner(); } }"
                          % (rd, G(rt), a, w, lo, name, name, resume_pc))
                else:
                    s += "cop0_write(%d, %s, 0x%03Xu, 0x%08Xu);" % (rd, G(rt), a, w)
                return s
            return unsup
        if op == 18:
            if w & (1 << 25): return "vector_op(0x%08Xu, 0x%03Xu);" % (w, a)
            e = (w >> 7) & 15
            if rs == 0:
                return setr(rt, "(uint32_t)(int32_t)(int16_t)(((uint16_t)R.vpr[%d][%d] << 8) | R.vpr[%d][%d])" % (rd, e, rd, (e + 1) & 15))
            if rs == 4:
                s = "R.vpr[%d][%d] = (uint8_t)(%s >> 8);" % (rd, e, G(rt))
                if e < 15: s += " R.vpr[%d][%d] = (uint8_t)%s;" % (rd, e + 1, G(rt))
                return s
            return unsup
        if op == 32: return setr(rt, "(uint32_t)(int32_t)(int8_t)ld8(%s)" % ea) or "(void)ld8(%s);" % ea
        if op == 33: return setr(rt, "(uint32_t)(int32_t)(int16_t)ld16(%s)" % ea) or "(void)ld16(%s);" % ea
        if op == 35: return setr(rt, "ld32(%s)" % ea) or "(void)ld32(%s);" % ea
        if op == 36: return setr(rt, "ld8(%s)" % ea) or "(void)ld8(%s);" % ea
        if op == 37: return setr(rt, "ld16(%s)" % ea) or "(void)ld16(%s);" % ea
        if op == 40: return "st8(%s, %s);" % (ea, G(rt))
        if op == 41: return "st16(%s, %s);" % (ea, G(rt))
        if op == 43: return "st32(%s, %s);" % (ea, G(rt))
        if op == 50: return "vload(0x%08Xu, 0x%03Xu);" % (w, a)
        if op == 58: return "vstore(0x%08Xu, 0x%03Xu);" % (w, a)
        return unsup

    def broke(a):
        return ("{ R.status |= SPS_HALT | SPS_BROKE; R.pc = 0x%03Xu; sClockBase += steps; R.steps = 0; R.aot = 0; aot_stat_tasks++; "
                "return (unsigned int)steps; }" % ((a + 4) & 0xFFC))

    text = bytes(img[lo:hi])
    E("/* generated by rsp_aot.py: IMEM 0x%03X-0x%03X */" % (lo, hi))
    E("static const uint8_t aot_%s_text[%d] = {%s};" % (name, len(text), ",".join("0x%02X" % b for b in text)))
    E("static unsigned int aot_%s_run(void)" % name)
    E("{")
    E("    unsigned long long steps = 0;")
    E("    uint32_t pc = R.pc;")
    E("    R.yielded = 0;")
    E("dispatch:")
    E("    switch (pc) {")
    for a in range(lo, hi, 4):
        E("    case 0x%03X: goto %s;" % (a, lab(a)))
    E("    default: R.pc = pc; sClockBase += steps; R.steps = 0; R.aot = 0; aot_stat_handback++; return (unsigned int)steps + host_rsp_run_inner();")
    E("    }")
    for a in range(lo, hi, 4):
        w = words[a]
        E("%s: /* %08X */" % (lab(a), w))
        br = branch_of(a, w)
        if br is None:
            b = body(a, w, False, "0x%03Xu" % ((a + 4) & 0xFFC))
            if b == "BREAK":
                E("    steps++; " + broke(a))
                continue
            E("    steps++; %s" % b)
            nxt = (a + 4) & 0xFFC
            if nxt >= hi or nxt < lo:
                E(jump_to(nxt))
            continue
        cond, tgt, link = br
        slot_a = (a + 4) & 0xFFC
        slot_w = words.get(slot_a)
        E("    steps++; {")
        E("        const int bt_ = %s;" % cond)
        if isinstance(tgt, int):
            E("        const uint32_t tg_ = 0x%03Xu;" % tgt)
        else:
            E("        const uint32_t tg_ = %s;" % tgt)
        if link and link[0] != 0:
            E("        R.gpr[%d] = 0x%03Xu;" % (link[0], link[1]))
        if slot_w is None:
            # the delay slot lies outside the program: let the interpreter do the slot and the jump (it re-evaluates nothing: we
            # stop before the slot, so the branch must not have been executed... instead refuse; not seen in these microcodes)
            E('        (void)bt_; (void)tg_; rsp_unsupported("branch at the end of a native microcode", 0x%03Xu, 0x%08Xu);' % (a, w))
            E("    }")
            continue
        if branch_of(slot_a, slot_w) is not None:
            E('        (void)bt_; (void)tg_; rsp_unsupported("branch in a branch delay slot", 0x%03Xu, 0x%08Xu);' % (slot_a, slot_w))
            E("    }")
            continue
        sb = body(slot_a, slot_w, True, "(bt_ ? tg_ : 0x%03Xu)" % ((a + 8) & 0xFFC))
        if sb == "BREAK":
            E("        (void)bt_; (void)tg_; steps++; " + broke(slot_a))
            E("    }")
            continue
        E("        steps++; %s" % sb)
        if isinstance(tgt, int):
            backward = tgt <= a
            chk = "if (steps > 200000000ull) aot_lost(0x%03Xu); " % a if backward else ""
            E("        if (bt_) { %s%s }" % (chk, jump_to(tgt, "").strip()))
        else:
            E("        if (bt_) { if (steps > 200000000ull) aot_lost(0x%03Xu); pc = tg_; goto dispatch; }" % a)
        E("    " + jump_to((a + 8) & 0xFFC, "").strip())
        E("    }")
    E("}")
    return "\n".join(out)


def main():
    outp = sys.argv[1]
    progs = []
    parts = ["/* GENERATED by scripts/rsp_aot/rsp_aot.py - contains microcode from the game ROM: never distribute. */"]
    for spec in sys.argv[2:]:
        name, path, lo, hi = spec.split(":")
        lo, hi = int(lo, 0), int(hi, 0)
        img = open(path, "rb").read()
        img = img + bytes(max(0, 4096 - len(img)))
        parts.append(gen_program(name, img, lo, hi))
        progs.append((name, lo, hi))
    tbl = ["static const struct aot_prog { const char *name; unsigned int (*run)(void); const uint8_t *text; uint32_t lo, len; } aot_progs[] = {"]
    for name, lo, hi in progs:
        tbl.append('    { "%s", aot_%s_run, aot_%s_text, 0x%03X, 0x%X },' % (name, name, name, lo, hi - lo))
    tbl.append("};")
    parts.append("\n".join(tbl))
    open(outp, "w").write("\n\n".join(parts) + "\n")

main()
