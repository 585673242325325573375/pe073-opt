#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
FNF 谱面 → HCC1 v3 二进制缓存 转换器（中文）
纯标准库实现，流式两遍扫描：内存占用只跟文件大小有关，不建 JSON 对象树。

用法：
  HccConverter.exe <谱面.json> [--out 输出.hcc] [--label 档案名] [--key folder__song]
不给参数时进入交互模式，可把 json 拖进来。
"""

import os
import re
import struct
import sys

MAGIC = 0x48434331  # 'HCC1'
VERSION = 5

# 与 ChartingState.noteTypeList 一致的旧谱面数字类型
OLD_TYPES = ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation']


class Scanner:
    __slots__ = ('d', 'n', 'i')

    def __init__(self, data):
        self.d = data
        self.n = len(data)
        self.i = 0

    def ws(self):
        d, n, i = self.d, self.n, self.i
        while i < n:
            c = d[i]
            if c <= 32:
                i += 1
            else:
                break
        self.i = i

    def peek(self):
        self.ws()
        if self.i >= self.n:
            raise ValueError('意外的文件结尾（第 %d 字节）' % self.i)
        return self.d[self.i]

    def expect(self, ch):
        self.ws()
        if self.d[self.i] != ch:
            raise ValueError('期望字符 %r，实际 %r（第 %d 字节）'
                             % (chr(ch), chr(self.d[self.i]), self.i))
        self.i += 1

    def string(self):
        self.ws()
        d = self.d
        if d[self.i] != 34:
            raise ValueError('期望字符串（第 %d 字节）' % self.i)
        i = self.i + 1
        buf = bytearray()
        while True:
            c = d[i]
            i += 1
            if c == 34:
                break
            if c == 92:  # 反斜杠
                e = d[i]
                i += 1
                if e in (34, 92, 47):
                    buf.append(e)
                elif e == 98:
                    buf.append(8)
                elif e == 102:
                    buf.append(12)
                elif e == 110:
                    buf.append(10)
                elif e == 114:
                    buf.append(13)
                elif e == 116:
                    buf.append(9)
                elif e == 117:  # \uXXXX
                    hx = d[i:i + 4]
                    i += 4
                    try:
                        cp = int(hx, 16)
                    except Exception:
                        cp = 63
                    buf.extend(chr(cp).encode('utf-8', 'ignore'))
                else:
                    buf.append(e)
            else:
                buf.append(c)
        self.i = i
        return buf.decode('utf-8', 'replace')

    def number(self):
        self.ws()
        d, n = self.d, self.n
        i = self.i
        # 容错：有些导出器会在这里写 null / true / false
        if d.startswith(b'null', i):
            self.i = i + 4
            return 0.0
        if d.startswith(b'true', i):
            self.i = i + 4
            return 1.0
        if d.startswith(b'false', i):
            self.i = i + 5
            return 0.0
        start = i
        while i < n and d[i] in b'-+0123456789.eE':
            i += 1
        self.i = i
        tok = d[start:i]
        if not tok:
            raise ValueError('期望数字（第 %d 字节）' % start)
        try:
            return float(tok)
        except Exception:
            return 0.0

    def skip_value(self):
        b = self.peek()
        if b == 123 or b == 91:  # { [
            open_c = b
            close_c = 125 if b == 123 else 93
            depth = 0
            d, n = self.d, self.n
            i = self.i
            while i < n:
                c = d[i]
                if c == 34:
                    i += 1
                    while i < n:
                        if d[i] == 92:
                            i += 2
                            continue
                        if d[i] == 34:
                            break
                        i += 1
                elif c == open_c:
                    depth += 1
                elif c == close_c:
                    depth -= 1
                    if depth == 0:
                        self.i = i + 1
                        return
                i += 1
            raise ValueError('括号不匹配（第 %d 字节）' % self.i)
        elif b == 34:
            self.string()
        else:
            d = self.d
            if d.startswith(b'true', self.i):
                self.i += 4
            elif d.startswith(b'false', self.i):
                self.i += 5
            elif d.startswith(b'null', self.i):
                self.i += 4
            else:
                self.number()

    def value(self):
        b = self.peek()
        if b == 34:
            return self.string()
        if b == 123 or b == 91:
            self.skip_value()
            return None
        d = self.d
        if d.startswith(b'true', self.i):
            self.i += 4
            return True
        if d.startswith(b'false', self.i):
            self.i += 5
            return False
        if d.startswith(b'null', self.i):
            self.i += 4
            return None
        return self.number()


def as_bool(v):
    return v is True


def parse_section(sc, sec_idx, on_note):
    """解析一个分节对象；返回该分节的元信息 dict。"""
    sc.expect(123)  # {
    sec = {
        'startTime': 0.0,
        'lengthInSteps': 16,
        'bpm': 0.0,
        'mustHit': False,
        'changeBPM': False,
        'altAnim': False,
        'gfSection': False,
        'typeOfSection': 0,
    }
    while True:
        sc.ws()
        if sc.peek() == 125:  # }
            sc.i += 1
            return sec
        if sc.peek() == 44:  # ,
            sc.i += 1
            continue
        key = sc.string()
        sc.expect(58)  # :
        if key == 'sectionNotes':
            sc.expect(91)  # [
            while True:
                b = sc.peek()
                if b == 93:  # ]
                    sc.i += 1
                    break
                if b == 44:
                    sc.i += 1
                    continue
                if b != 91:
                    sc.skip_value()
                    continue
                # 单个音符数组 [time, data, sus, type, ...]，字段可缺、可为 null
                sc.expect(91)
                var_t = 0.0
                var_d = 0.0
                var_s = 0.0
                var_typ = ''
                slot = 0
                while True:
                    b4 = sc.peek()
                    if b4 == 93:
                        sc.i += 1
                        break
                    if b4 == 44:
                        sc.i += 1
                        continue
                    v = sc.value()
                    if slot == 0:
                        if isinstance(v, float):
                            var_t = v
                    elif slot == 1:
                        if isinstance(v, float):
                            var_d = v
                    elif slot == 2:
                        if isinstance(v, float):
                            var_s = v
                    elif slot == 3:
                        if isinstance(v, str):
                            var_typ = v
                        elif type(v) is float:
                            tno = int(v)
                            var_typ = OLD_TYPES[tno] if 0 <= tno < len(OLD_TYPES) else ''
                    # 其余字段（mustHit 布尔等）忽略
                    slot += 1
                on_note(sec_idx, var_t, var_d, var_s, var_typ)
        else:
            v = sc.value()
            if key == 'startTime':
                sec['startTime'] = v if isinstance(v, float) else 0.0
            elif key == 'lengthInSteps':
                sec['lengthInSteps'] = int(v) if isinstance(v, float) else 16
            elif key == 'bpm':
                sec['bpm'] = v if isinstance(v, float) else 0.0
            elif key == 'mustHitSection':
                sec['mustHit'] = as_bool(v)
            elif key == 'changeBPM':
                sec['changeBPM'] = as_bool(v)
            elif key == 'altAnim':
                sec['altAnim'] = as_bool(v)
            elif key == 'gfSection':
                sec['gfSection'] = as_bool(v)
            elif key == 'typeOfSection':
                sec['typeOfSection'] = int(v) if isinstance(v, float) else 0


def parse_sections(sc, on_section, on_note):
    """读取一个分节数组 [ {sectionNotes...}, ... ]"""
    sc.expect(91)
    sec_idx = 0
    while True:
        b = sc.peek()
        if b == 93:
            sc.i += 1
            break
        if b == 44:
            sc.i += 1
            continue
        sec = parse_section(sc, sec_idx, on_note)
        on_section(sec_idx, sec)
        sec_idx += 1
    return sec_idx


def parse(data, on_section, on_note):
    """两遍扫描共用：遍历顶层 song 对象。"""
    sc = Scanner(data)
    meta = {}
    events_raw = None
    sc.expect(123)
    while True:
        b = sc.peek()
        if b == 125:
            sc.i += 1
            break
        if b == 44:
            sc.i += 1
            continue
        key = sc.string()
        sc.expect(58)
        if key == 'song' and sc.peek() == 34:
            # 顶层直接就是 song 数据、且 song 字段是歌名（不是嵌套对象）
            meta[key] = sc.value()
        elif key == 'song':
            sc.expect(123)
            while True:
                b2 = sc.peek()
                if b2 == 125:
                    sc.i += 1
                    break
                if b2 == 44:
                    sc.i += 1
                    continue
                k = sc.string()
                sc.expect(58)
                if k == 'notes':
                    parse_sections(sc, on_section, on_note)
                elif k == 'events':
                    start = sc.i
                    sc.skip_value()
                    events_raw = data[start:sc.i]
                else:
                    meta[k] = sc.value()
        elif key == 'notes' and sc.peek() == 91:
            # 少数导出器不带 song 包裹，直接把分节数组挂在顶层
            parse_sections(sc, on_section, on_note)
        elif key == 'events':
            start = sc.i
            sc.skip_value()
            events_raw = data[start:sc.i]
        else:
            meta[key] = sc.value()
    return meta, events_raw


def sanitize(name):
    out = []
    for ch in name:
        if ch.isalnum() or ch in '-_.':
            out.append(ch)
        else:
            out.append('_')
    return ''.join(out) or '_'


class Counter(object):
    def __init__(self):
        self.total = 0
        self.sections = []
        self.types = []
        self.type_map = {}
        self.nonzero1 = 0      # n[1] 不为 0 的条数
        self.mask2 = 0         # n[2] 落在 0..3 的 lane 覆盖位

    def on_section(self, idx, sec):
        self.sections.append(sec)

    def on_note(self, idx, t, nd, sus, typ):
        self.total += 1
        try:
            v1 = int(nd)
        except Exception:
            v1 = 0
        if v1 != 0:
            self.nonzero1 += 1
        try:
            v2 = int(sus)
        except Exception:
            v2 = 0
        if 0 <= v2 <= 7:
            self.mask2 |= 1 << (v2 & 3)
        if typ not in self.type_map:
            self.type_map[typ] = len(self.types)
            self.types.append(typ)


def w_int(f, v):
    f.write(struct.pack('<i', v))


def w_float(f, v):
    f.write(struct.pack('<f', v))


def w_str(f, s):
    if s is None:
        s = ''
    f.write(struct.pack('<i', len(s)))
    if s:
        f.write(bytes(ord(c) & 0xFF for c in s))


def convert(json_path, out_path, label='auto', log=None, progress=None):
    def p(msg):
        if log is not None:
            log(msg)
        else:
            print(msg)
    p('读取谱面：%s' % json_path)
    with open(json_path, 'rb') as fp:
        data = fp.read()
    if data.startswith(b'\xef\xbb\xbf'):          # UTF-8 BOM
        data = data[3:]
        p('检测到 UTF-8 BOM，已去除')
    elif data.startswith(b'\xff\xfe') or data.startswith(b'\xfe\xff'):
        p('检测到 UTF-16 编码，先转成 UTF-8 再扫描（会额外占一份内存）')
        try:
            data = data.decode('utf-16').encode('utf-8')
        except Exception as e:
            raise ValueError('UTF-16 解码失败：%s' % e)
    p('文件大小：%.1f MB' % (len(data) / 1048576.0))

    p('第一遍扫描：统计音符数 / noteType / 分节表 …')
    counter = Counter()
    meta1, events1 = parse(data, counter.on_section, counter.on_note)
    total = counter.total
    sections = counter.sections
    types = counter.types
    p('  音符总数：%d' % total)
    p('  分节数：%d' % len(sections))
    p('  noteType 数：%d' % len(types))
    if total < 1:
        raise ValueError('没有读到任何音符，请确认这是 Psych 谱面 JSON')

    meta = meta1
    events_raw = events1 if events1 is not None else b'[]'

    def num(k, dflt):
        v = meta.get(k)
        return v if isinstance(v, float) else dflt

    def txt(k, dflt):
        v = meta.get(k)
        return v if isinstance(v, str) else dflt

    bpm = num('bpm', 0.0)

    swap_all = (counter.nonzero1 == 0) and (bin(counter.mask2 & 15).count('1') >= 3)
    if swap_all:
        p('  ！整谱 n[1] 全为 0 且 n[2] 分布像 lane：按 [time,sustain,lane,type] 读取')
    else:
        p('  字段顺序：[time,lane,sustain,type]（标准）')
    p('第二遍扫描：写入 .hcc …')
    tpath = out_path + '.part'
    f = open(tpath, 'wb')
    try:
        w_int(f, MAGIC)
        w_int(f, VERSION)
        w_str(f, txt('song', ''))
        w_float(f, bpm)
        w_float(f, num('speed', 1.0))
        w_str(f, txt('player1', 'bf'))
        w_str(f, txt('player2', 'dad'))
        w_str(f, txt('gfVersion', 'gf'))
        w_str(f, txt('stage', ''))
        f.write(bytes([1 if meta.get('needsVoices', True) is not False else 0]))
        f.write(bytes([1 if meta.get('disableNoteRGB') is True else 0]))
        w_str(f, txt('arrowSkin', ''))
        w_str(f, txt('splashSkin', ''))
        w_str(f, txt('gameOverChar', ''))
        w_str(f, txt('gameOverSound', ''))
        w_str(f, txt('gameOverLoop', ''))
        w_str(f, txt('gameOverEnd', ''))
        w_str(f, events_raw.decode('utf-8', 'replace'))
        w_int(f, len(types))
        for t in types:
            w_str(f, t)

        # 分节表
        w_int(f, len(sections))
        for sec in sections:
            w_float(f, sec['startTime'] if sec['startTime'] else 0.0)
            w_int(f, sec['lengthInSteps'] if sec['lengthInSteps'] else 16)
            sbpm = sec['bpm'] if sec['bpm'] else 0.0
            w_float(f, sbpm)
            flags = 0
            if sec['mustHit']:
                flags |= 1
            if sec['changeBPM']:
                flags |= 2
            if sec['altAnim']:
                flags |= 4
            if sec['gfSection']:
                flags |= 8
            flags |= (int(sec['typeOfSection']) & 15) << 4
            w_int(f, flags)

        w_int(f, total)

        written = [0]

        import array as _array
        buf_t = _array.array('i')
        buf_s = _array.array('i')
        buf_p = _array.array('I')

        def on_note(idx, t, nd, sus, typ):
            _lane = sus if swap_all else nd
            _sus = nd if swap_all else sus
            ni = int(_lane)
            note_data = ni % 4
            must_press = sections[idx]['mustHit'] if idx < len(sections) else False
            if ni > 3:
                must_press = not must_press
            gf_note = sections[idx]['gfSection'] and ni < 4
            ti = counter.type_map.get(typ, 0)
            pack = (note_data & 7) | ((ti & 1023) << 3)
            if must_press:
                pack |= 1 << 13
            if gf_note:
                pack |= 1 << 14
            sec_bit = min(idx, 1023) & 1023
            pack |= sec_bit << 15
            # 亚毫秒余数：第 25~31 位（7 bit，1ms/128 ≈ 7.8µs）
            tms = int(t // 1)
            sub = int(round((t - tms) * 128))
            if sub < 0:
                sub = 0
            if sub > 127:
                sub = 127
            pack |= sub << 25
            buf_t.append(tms)
            try:
                _susv = int(_sus)
            except Exception:
                _susv = 0
            buf_s.append(_susv)
            buf_p.append(pack)
            written[0] += 1
            if progress is not None and (written[0] % 200000) == 0:
                progress(written[0] / float(total))

        parse(data, lambda idx, sec: None, on_note)
        if written[0] != total:
            raise ValueError('两遍计数不一致：%d vs %d' % (written[0], total))

        # ---- 写盘前按时间稳定排序（游标读取依赖表有序）----
        n = total
        disorder = 0
        for i in range(1, n):
            if buf_t[i] < buf_t[i - 1]:
                disorder += 1
        p('  乱序处：%d' % disorder)
        if disorder > 0 and n > 0:
            mn = min(buf_t)
            mx = max(buf_t)
            span = mx - mn + 1
            if 0 < span <= 8000000:
                cnt = _array.array('i', bytes(4 * span))
                for v in buf_t:
                    cnt[v - mn] += 1
                acc = 0
                for b in range(span):
                    c = cnt[b]
                    cnt[b] = acc
                    acc += c
                ot = _array.array('i', bytes(4 * n))
                osu = _array.array('i', bytes(4 * n))
                op = _array.array('I', bytes(4 * n))
                for i in range(n):
                    b = buf_t[i] - mn
                    pos = cnt[b]
                    cnt[b] = pos + 1
                    ot[pos] = buf_t[i]
                    osu[pos] = buf_s[i]
                    op[pos] = buf_p[i]
                buf_t, buf_s, buf_p = ot, osu, op
                p('  已按时间重排（计数排序，稳定）')
            else:
                p('  ！时间跨度太大（%d ms），跳过重排' % span)

        rec = struct.Struct('<iiI')
        for i in range(n):
            f.write(rec.pack(buf_t[i], buf_s[i], buf_p[i] & 0xFFFFFFFF))
        f.close()
        os.replace(tpath, out_path)
    except Exception:
        f.close()
        if os.path.exists(tpath):
            os.remove(tpath)
        raise

    size = os.path.getsize(out_path)
    p('完成：%s' % out_path)
    p('  音符 %d 个，文件 %.1f MB' % (total, size / 1048576.0))
    if abs(size - (total * 12)) > 4096 * 1024:
        p('  （提示：文件比“音符×12字节”大一些，说明 events/分节表较大，属正常）')
    return total


def guess_paths(json_path):
    folder = os.path.basename(os.path.dirname(json_path))
    song = os.path.splitext(os.path.basename(json_path))[0]
    key = '%s__%s' % (sanitize(folder.lower()), sanitize(song.lower()))
    return key, 'auto'


def main():
    if os.name == 'nt':
        try:
            os.system('chcp 65001 >nul')
        except Exception:
            pass
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass

    args = [a for a in sys.argv[1:]]
    if not args:
        print('=' * 56)
        print(' Psych 谱面 → .hcc 二进制缓存 转换器')
        print('=' * 56)
        print('把谱面 .json 路径粘贴进来（可直接拖进窗口），回车：')
        line = sys.stdin.readline().strip().strip('"')
        if not line:
            print('没有输入路径，退出。')
            return 2
        args = [line]

    json_path = args[0]
    out_path = None
    label = 'auto'
    key = None
    i = 1
    while i < len(args):
        a = args[i]
        if a == '--out' and i + 1 < len(args):
            out_path = args[i + 1]; i += 2
        elif a == '--label' and i + 1 < len(args):
            label = args[i + 1]; i += 2
        elif a == '--key' and i + 1 < len(args):
            key = args[i + 1]; i += 2
        else:
            i += 1

    if not os.path.exists(json_path):
        print('找不到文件：%s' % json_path)
        return 2

    key_guess, label_default = guess_paths(json_path)
    if key is None:
        key = key_guess
    if label == 'auto' and label_default != 'auto':
        label = label_default

    if out_path is None:
        out_path = os.path.join(os.path.dirname(json_path), os.path.splitext(os.path.basename(json_path))[0] + '.hcc')

    try:
        total = convert(json_path, out_path, label)
    except Exception as e:
        print('转换失败：%s' % e)
        return 1

    print('')
    print('下一步（放进游戏）：')
    print('  1) 在游戏根目录建目录 mods/cache/%s/' % key)
    print('  2) 把刚生成的 .hcc 改名成 %s.hcc 放进该目录' % label)
    print('  3) Options → Optimizations → 打开「谱面二进制缓存」')
    print('  4) Options → Optimizations → 缓存档案选择 %s' % label)
    print('  （如果你直接用 --out 指定到 mods/cache/%s/%s.hcc，就跳过 1、2）' % (key, label))
    return 0


if __name__ == '__main__':
    sys.exit(main())
