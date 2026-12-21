#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
谱面 → .hcc 转换器（图形界面，中文）
依赖：tkinter（Python 自带）；转换核心复用 hcc_conv.py
"""

import json
import os
import queue
import sys
import threading
import tkinter as tk
from tkinter import filedialog, messagebox, ttk

try:
    import hcc_conv
except Exception as e:  # pragma: no cover
    hcc_conv = None


CONFIG_DIR = os.path.join(os.environ.get('APPDATA', os.path.expanduser('~')), 'HccConverter')
CONFIG_PATH = os.path.join(CONFIG_DIR, 'config.json')


def load_cfg():
    try:
        with open(CONFIG_PATH, 'r', encoding='utf-8') as f:
            return json.load(f)
    except Exception:
        return {}


def save_cfg(cfg):
    try:
        os.makedirs(CONFIG_DIR, exist_ok=True)
        with open(CONFIG_PATH, 'w', encoding='utf-8') as f:
            json.dump(cfg, f, ensure_ascii=False, indent=2)
    except Exception:
        pass


def song_path(s):
    """近似 Psych 的 formatToSongPath：小写、空格转 -、去掉非法字符"""
    s = s.replace('\\', '/').split('/')[-1]
    s = s.lower().replace(' ', '-')
    for ch in '~`%*:<>?[]|"':
        s = s.replace(ch, '')
    return s


def derive_key(json_path, game_root):
    """推出 mods/cache 下应该用的目录名：folder__song"""
    p = json_path.replace('\\', '/')
    d = p.rsplit('/', 1)[0] if '/' in p else ''
    parts = [x for x in d.split('/') if x]
    parent = parts[-1] if parts else ''
    if 'data' in parts:
        i = len(parts) - 1 - parts[::-1].index('data')
        if i + 1 < len(parts):
            parent = parts[i + 1]
    song = os.path.splitext(parts[-1] if False else p.rsplit('/', 1)[-1])[0]
    return '%s__%s' % (hcc_conv.sanitize(song_path(parent)), hcc_conv.sanitize(song_path(song)))


class App(object):
    def __init__(self):
        self.cfg = load_cfg()
        self.files = []
        self.q = queue.Queue()
        self.running = False

        self.root = tk.Tk()
        self.root.title('Psych 谱面 → .hcc 转换器')
        self.root.geometry('880x620')
        self.root.minsize(760, 560)

        style = ttk.Style()
        try:
            style.theme_use('clam')
        except Exception:
            pass

        pad = {'padx': 10, 'pady': 6}

        # 游戏目录
        frm1 = ttk.LabelFrame(self.root, text='1. 游戏根目录（含 mods 文件夹的那个目录）')
        frm1.pack(fill='x', **pad)
        self.var_game = tk.StringVar(value=self.cfg.get('game_root', ''))
        ttk.Entry(frm1, textvariable=self.var_game).pack(side='left', fill='x', expand=True, padx=(8, 4), pady=8)
        ttk.Button(frm1, text='浏览…', command=self.pick_game).pack(side='left', padx=(0, 8), pady=8)

        # 谱面
        frm2 = ttk.LabelFrame(self.root, text='2. 要转换的谱面（可多选）')
        frm2.pack(fill='both', expand=False, **pad)
        bar = ttk.Frame(frm2)
        bar.pack(fill='x', padx=8, pady=(8, 4))
        ttk.Button(bar, text='添加 json…', command=self.add_files).pack(side='left')
        ttk.Button(bar, text='清空', command=self.clear_files).pack(side='left', padx=6)
        ttk.Label(bar, text='档案名：').pack(side='left', padx=(20, 2))
        self.var_label = tk.StringVar(value=self.cfg.get('label', 'auto') or 'auto')
        ttk.Entry(bar, textvariable=self.var_label, width=16).pack(side='left')

        self.listbox = tk.Listbox(frm2, height=8, activestyle='none')
        self.listbox.pack(fill='both', expand=True, padx=8, pady=(0, 8))

        # 操作
        frm3 = ttk.Frame(self.root)
        frm3.pack(fill='x', **pad)
        self.btn_go = ttk.Button(frm3, text='开始转换', command=self.start)
        self.btn_go.pack(side='left')
        self.pbar = ttk.Progressbar(frm3, mode='determinate', maximum=100)
        self.pbar.pack(side='left', fill='x', expand=True, padx=10)
        self.var_status = tk.StringVar(value='等待中')
        ttk.Label(frm3, textvariable=self.var_status, width=22).pack(side='left')

        # 日志
        frm4 = ttk.LabelFrame(self.root, text='日志')
        frm4.pack(fill='both', expand=True, **pad)
        self.txt = tk.Text(frm4, height=12, wrap='word')
        self.txt.pack(fill='both', expand=True, padx=8, pady=8)
        sb = ttk.Scrollbar(self.txt, command=self.txt.yview)
        sb.pack(side='right', fill='y')
        self.txt.configure(yscrollcommand=sb.set)

        self.root.after(120, self.pump)
        self.log('提示：先选游戏根目录，转换结果会自动放进 mods\\cache\\<folder>__<song>\\ 下。')

    # ---------- 基础 ----------
    def log(self, msg):
        self.txt.insert('end', msg + '\n')
        self.txt.see('end')

    def pick_game(self):
        p = filedialog.askdirectory(title='选择 Psych Engine 游戏根目录（选择含 mods 的那层）')
        if p:
            self.var_game.set(p)
            self.cfg['game_root'] = p
            save_cfg(self.cfg)
            self.refresh()

    def add_files(self):
        ps = filedialog.askopenfilenames(title='选择谱面 json（可多选）',
                                         filetypes=[('谱面 JSON', '*.json'), ('所有文件', '*.*')])
        for p in ps:
            if p not in self.files:
                self.files.append(p)
        self.refresh()

    def clear_files(self):
        self.files = []
        self.refresh()

    def label(self):
        v = (self.var_label.get() or '').strip()
        return v if v else 'auto'

    def out_path_for(self, json_path):
        lab = hcc_conv.sanitize(self.label())
        game = self.var_game.get().strip()
        if game:
            key = derive_key(json_path, game)
            return os.path.join(game, 'mods', 'cache', key, lab + '.hcc')
        p = json_path.replace('\\', '/')
        base = p.rsplit('.', 1)[0] if '.' in p.rsplit('/', 1)[-1] else p
        return base + '.' + lab + '.hcc'

    def refresh(self):
        self.listbox.delete(0, 'end')
        if not self.files:
            self.listbox.insert('end', '（还没添加谱面）')
            return
        for p in self.files:
            self.listbox.insert('end', '%s  →  %s' % (os.path.basename(p), self.out_path_for(p)))

    # ---------- 转换 ----------
    def start(self):
        if self.running:
            return
        if not self.files:
            messagebox.showwarning('提示', '先添加至少一个谱面 json。')
            return
        if hcc_conv is None:
            messagebox.showerror('错误', '转换核心 hcc_conv.py 缺失，无法运行。')
            return
        self.cfg['game_root'] = self.var_game.get().strip()
        self.cfg['label'] = self.label()
        save_cfg(self.cfg)
        self.running = True
        self.btn_go.configure(state='disabled')
        self.pbar['value'] = 0
        self.var_status.set('准备中…')
        t = threading.Thread(target=self.worker, args=(list(self.files), self.label()), daemon=True)
        t.start()

    def worker(self, files, label):
        ok = 0
        fail = 0
        try:
            for i, f in enumerate(files):
                out = self.out_path_for(f)
                os.makedirs(os.path.dirname(out), exist_ok=True)
                self.q.put(('status', '转换 %d/%d' % (i + 1, len(files))))
                self.q.put(('log', ''))
                self.q.put(('log', '=== %s' % os.path.basename(f)))
                try:
                    hcc_conv.convert(f, out, label,
                                     log=lambda m: self.q.put(('log', m)),
                                     progress=lambda frac: self.q.put(('prog', (i + frac) / len(files))))
                    self.q.put(('log', '已写入：%s' % out))
                    ok += 1
                except Exception as e:
                    self.q.put(('log', '失败：%s' % e))
                    fail += 1
            self.q.put(('prog', 1.0))
            self.q.put(('status', '完成 成功%d 失败%d' % (ok, fail)))
            self.q.put(('done', None))
        except Exception as e:
            self.q.put(('log', '意外错误：%s' % e))
            self.q.put(('done', None))

    def pump(self):
        try:
            while True:
                kind, val = self.q.get_nowait()
                if kind == 'log':
                    self.log(val)
                elif kind == 'prog':
                    self.pbar['value'] = max(0, min(100, val * 100))
                elif kind == 'status':
                    self.var_status.set(val)
                elif kind == 'done':
                    self.running = False
                    self.btn_go.configure(state='normal')
        except queue.Empty:
            pass
        self.root.after(120, self.pump)

    def run(self):
        self.refresh()
        self.root.mainloop()


def main():
    if hcc_conv is None:
        print('缺少 hcc_conv.py')
        return 2
    App().run()
    return 0


if __name__ == '__main__':
    sys.exit(main())
