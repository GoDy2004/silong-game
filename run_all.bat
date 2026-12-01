@echo off
REM Runs every SILONG game test, one after another.
REM
REM Put the path to your Godot executable here, then run this file from
REM the root of the game repository (the folder holding scenes/ and
REM scripts/).

set GODOT="C:\Godot\Godot_v4.7.2-stable_win64.exe"

for %%f in (tests\CASE_*.gd) do (
    %GODOT% --headless --audio-driver Dummy --path . --script res://tests/%%~nf.gd
)

echo.
echo Done. Twenty-six cases.
pause
