@echo off
chcp 65001 >nul
title Psych 谱面 -> HCC v5 转换器
if exist HccConverterGUI.exe (
    HccConverterGUI.exe
    goto :eof
)
where python >nul 2>nul
if %errorlevel%==0 (
    python hcc_gui.py
    goto :eof
)
where py >nul 2>nul
if %errorlevel%==0 (
    py hcc_gui.py
    goto :eof
)
echo.
echo 没找到 Python。两种办法：
echo   1) 装 Python 3（勾选 Add to PATH），再双击本文件
echo   2) 用命令行版： python hcc_conv.py "谱面.json" --label auto
echo.
pause
