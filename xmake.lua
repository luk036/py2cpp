set_languages("c++20")
set_version("1.6.7")

-- Termux/Android: xmake may resolve system fmt/spdlog/abseil whose include
-- dir is $PREFIX/include. Added as `-isystem`, that dir shadows libc++'s
-- C wrappers (<string.h>, <math.h>, ...). Treat external package headers as
-- normal `-I` so the compiler keeps its own libc++ search order.
if os.getenv("PREFIX") then
    set_policy("package.include_external_headers", false)
end

-- MSVC has no gcov runtime, so only add the coverage mode where it can work.
if is_plat("windows") then
    add_rules("mode.debug", "mode.release")
else
    add_rules("mode.debug", "mode.release", "mode.coverage")
end

add_requires("doctest", {alias = "doctest"})
add_requires("fmt", {alias = "fmt"})
-- py2cpp/nx2bgl.hpp is an optional adapter that expects Boost.Graph to be provided
-- by the consumer; the library, tests, and standalone executable do not require Boost.

-- Coverage is gcov-based (GCC/Clang). MSVC has no gcov runtime, so warn instead
-- of silently pretending the build is instrumented.
if is_mode("coverage") and is_plat("windows") then
    print("warning: coverage mode requires GCC/Clang (gcov); MSVC builds will not be instrumented")
end

if is_plat("linux") then
    set_warnings("all", "error")
    add_cxflags("-Wconversion", {force = true})
    -- Check if we're on Termux/Android
    local termux_prefix = os.getenv("PREFIX")
    if termux_prefix then
        add_cxflags("-Wno-unused-command-line-argument", {force = true})
        add_sysincludedirs(termux_prefix .. "/include/c++/v1", {public = true})
    end
elseif is_plat("windows") then
    add_cxflags("/EHsc /utf-8 /W4 /WX /wd4702", {force = true})
end

-- Host-native tuning is opt-in: it makes binaries non-portable and builds
-- non-reproducible, so it is off by default.
if is_mode("release") and has_config("native") then
    if is_plat("windows") then
        add_cxflags("/arch:AVX2", {force = true})
    else
        add_cxflags("-march=native", "-mtune=native", {force = true})
    end
end

set_optimize("fastest")

-- ---------------------------------------------------------------------------
-- Options (mirror the CMake configuration)
-- ---------------------------------------------------------------------------
option("tests")
    set_default(true)
    set_showmenu(true)
    set_description("Build the doctest suite")

option("native")
    set_default(false)
    set_showmenu(true)
    set_description("Tune release builds for the host CPU")

-- ---------------------------------------------------------------------------
-- Library target (header-only)
-- ---------------------------------------------------------------------------
target("Py2Cpp")
    set_kind("headeronly")
    add_headerfiles("include/(py2cpp/**.hpp)")
    add_includedirs("include", {public = true})
    add_rules("utils.install.cmake_importfiles")

-- ---------------------------------------------------------------------------
-- Tests
-- ---------------------------------------------------------------------------
if has_config("tests") then
    target("test_py2cpp")
        set_kind("binary")
        add_deps("Py2Cpp")
        add_files("test/source/*.cpp")
        add_packages("doctest", "fmt")
        add_tests("default")
end
