@echo off
chcp 65001 >nul
title Psych 谱面 -> HCC v5 转换器（命令行）
where python >nul 2>nul
if %errorlevel%==0 (
    python hcc_conv.py
    goto :eof
)
where py >nul 2>nul
if %errorlevel%==0 (
    py hcc_conv.py
    goto :eof
)
echo 没找到 Python，请先安装 Python 3 并勾选 Add to PATH。
pause
