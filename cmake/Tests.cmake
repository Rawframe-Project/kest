# The gate as ctest tests. Each runs from the root of the tree against this
# build (KEST_BUILD), building its hosts with this build's compiler (CC), and
# every check under tools/ runs through tools/ask.sh, which holds it to saying
# what it did or why it refused. Labels pick a tier:
#   fast    the loop while writing a change: the fast tier, the guide, the
#           regression programs and the conformance trace
#   gate    the gate's own steps and every check in tools/
# A CI cell runs the labels its test preset names; docs/operations/checks.md
# says what each test holds.
find_program(KEST_SH sh REQUIRED)
find_package(Python3 REQUIRED COMPONENTS Interpreter)

# GCC's AddressSanitizer on arm64 looks for room among all the frames it keeps to
# find a use of one that was returned from, at every call: a program of 52
# milliseconds took 69 seconds there. It is not asked for that there; it is on
# x86-64, by the same compiler.
set(kest_asked "")
if(CMAKE_C_COMPILER_ID STREQUAL "GNU" AND
   CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|arm64)$")
  set(kest_asked ";ASAN_OPTIONS=detect_stack_use_after_return=0")
endif()

function(kest_test name label)
  add_test(NAME ${name} COMMAND ${ARGN} WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
  set_tests_properties(${name} PROPERTIES
    LABELS "${label}"
    ENVIRONMENT "KEST_BUILD=${PROJECT_BINARY_DIR};CC=${CMAKE_C_COMPILER}${kest_asked}")
endfunction()

# A check under tools/, asked the way the gate asks one.
function(kest_check name label)
  kest_test(${name} ${label} ${KEST_SH} tools/ask.sh ${name} ${ARGN})
endfunction()

# What every platform has to print, byte for byte.
kest_test(conformance fast ${KEST_SH} tools/conformance.sh $<TARGET_FILE:kest>
          ${PROJECT_BINARY_DIR}/conformance.trace test/conformance.trace)
# And a path no code page has, which is Windows' question more than any other.
kest_check(paths gate ${KEST_SH} tools/check-paths.sh ${Python3_EXECUTABLE})
# And a number read and written as the C library does, which it does not ask.
kest_check(numbers fast $<TARGET_FILE:numbers>)
# And that a machine's stack and the loops it runs lie apart in their pages.
kest_check(apart fast $<TARGET_FILE:apart>)
# And that a type which holds itself is found, however it came to.
kest_check(stands fast $<TARGET_FILE:stands>)
# And that the machine hands over in the fast way wherever the compiler has it,
# told by the compiler's name.
if(CMAKE_C_COMPILER_ID MATCHES "GNU|Clang")
  kest_check(dispatch fast $<TARGET_FILE:dispatch> table)
else()
  kest_check(dispatch fast $<TARGET_FILE:dispatch> switch)
endif()
# And that the loop keeps its place in the code in a register, where gcc has few.
if(CMAKE_C_COMPILER_ID STREQUAL "GNU" AND CMAKE_SYSTEM_PROCESSOR MATCHES "x86_64|AMD64" AND NOT WIN32)
  kest_check(place fast ${Python3_EXECUTABLE} tools/place.py $<TARGET_FILE:libkest>)
  set_tests_properties(place PROPERTIES SKIP_RETURN_CODE 77)
endif()
# And what a program answers, reckoned outside this language.
kest_check(reckoned fast ${Python3_EXECUTABLE} tools/reckoned.py $<TARGET_FILE:kest>)
# And what one made of names written from names answers, where every pass that
# counts who writes a slot is asked to count.
kest_check(passes fast ${Python3_EXECUTABLE} tools/passes.py $<TARGET_FILE:kest>)
# And that a block of working memory leaves nothing reached that it gave back,
# where the build that closes it is one of those asked for.
if(TARGET kest-debug)
  kest_check(blocks fast ${Python3_EXECUTABLE} tools/blocks.py $<TARGET_FILE:judge-debug>)
  # And that an instruction which goes over a lot is charged to a budget for it.
  kest_check(weighs fast ${Python3_EXECUTABLE} tools/weighs.py $<TARGET_FILE:kest> $<TARGET_FILE:judge-debug>)
  # And that a program with a mistake in it is gone through to its end.
  kest_check(nearly gate ${Python3_EXECUTABLE} tools/nearly.py $<TARGET_FILE:judge-debug>)
  # And that a build ends well wherever a ceiling ends it.
  kest_check(starved fast ${Python3_EXECUTABLE} tools/starved.py $<TARGET_FILE:starved-debug>)
  kest_check(halted gate ${Python3_EXECUTABLE} tools/halted.py $<TARGET_FILE:judge-debug> 20)
  # And that what a host asks by name does not go over the whole program.
  kest_check(asks gate ${Python3_EXECUTABLE} tools/asks.py $<TARGET_FILE:judge-debug>)
  # And that an array which a call puts in two places is one to both judges.
  kest_check(twice gate ${Python3_EXECUTABLE} tools/twice.py $<TARGET_FILE:judge-debug>)
  # And that a body which says less of itself than it does is found out.
  kest_check(less gate ${Python3_EXECUTABLE} tools/twice.py $<TARGET_FILE:judge-debug> --less)
endif()
if(NOT MSVC)
  # In parts, as the regression programs are below.
  foreach(part RANGE 1 4)
    math(EXPR first "991 + 10 * ${part}")
    kest_check(passes-as-c-${part} gate ${Python3_EXECUTABLE} tools/passes.py
               $<TARGET_FILE:kest> --programs ${first} 10
               --compiled ${CMAKE_C_COMPILER} ${PROJECT_BINARY_DIR})
  endforeach()
endif()
# And, by a compiler of Microsoft's kind, that neither the machine nor the
# written C can be built where arithmetic may be fast.
if(MSVC)
  foreach(name fast_machine fast_written)
    kest_test(${name} fast ${CMAKE_COMMAND} --build ${PROJECT_BINARY_DIR}
              --config $<CONFIG> --target ${name})
    set_tests_properties(${name} PROPERTIES RUN_SERIAL ON
      PASS_REGULAR_EXPRESSION "build [Kwh][a-z A-Z]*without -ffast-math")
  endforeach()
endif()
# And what only the machine can say of itself, when it is started.
if(TARGET contracted_machine)
  kest_test(contracted_machine fast ${CMAKE_COMMAND} --build ${PROJECT_BINARY_DIR}
            --config $<CONFIG> --target contracted_machine)
  set_tests_properties(contracted_machine PROPERTIES RUN_SERIAL ON
    PASS_REGULAR_EXPRESSION "K0674")
endif()
if(WIN32)
  # The regression programs by a check of their own: a shell that starts eight
  # processes a program is what costs most there.
  kest_check(regressions gate ${Python3_EXECUTABLE} tools/regress_windows.py
             $<TARGET_FILE:kest> $<TARGET_FILE:libkest> ${CMAKE_C_COMPILER})
  return()
endif()

set(kest_sources "$(find examples lib -name '*.kest' | sort)")
set(kest_instruments "$(find tools -name '*.kest' | sort)")
set(kest_workloads "$(find bench -name '*.kest' | sort)")

kest_check(fast fast ${KEST_SH} tools/fast.sh)
kest_check(guide fast ${Python3_EXECUTABLE} tools/check_guide.py)
# In parts that run side by side: one after another they are the longest test
# there is on a small runner. Stopped well before the job is, so that the log
# says which program it was in.
foreach(part RANGE 1 4)
  kest_check(regressions-${part} fast ${KEST_SH} tools/check-regress.sh ${part} 4)
  set_tests_properties(regressions-${part} PROPERTIES TIMEOUT 720)
endforeach()

kest_check(tables gate ${KEST_SH} tools/check-tables.sh)
kest_check(header gate ${KEST_SH} tools/check-header.sh)
kest_check(lends gate ${KEST_SH} tools/check-lends.sh)
kest_check(verifier gate ${KEST_SH} tools/check-verifier.sh)
kest_check(work gate ${KEST_SH} tools/check-work.sh)
kest_check(growth gate ${Python3_EXECUTABLE} tools/growth.py $<TARGET_FILE:kest>)
kest_check(prices gate ${Python3_EXECUTABLE} tools/prices.py $<TARGET_FILE:kest>)
kest_check(formatting gate ${KEST_SH} -c
           "tools/check-fmt.sh ${kest_sources} ${kest_instruments} ${kest_workloads}")
kest_check(commands gate ${KEST_SH} -c "tools/check-commands.sh ${kest_sources}")
kest_check(backend gate ${KEST_SH} tools/check-c.sh)
kest_check(edges gate ${KEST_SH} tools/check-edges.sh)
foreach(part RANGE 1 3)
  kest_check(compiled-${part} gate ${KEST_SH} -c
             "tools/check-compiled.sh ${part} 3 ${kest_sources} ${kest_workloads}")
endforeach()
kest_check(costs gate ${KEST_SH} tools/check-costs.sh)
kest_check(memory gate ${KEST_SH} tools/check-memory.sh)
kest_check(ceilings gate ${KEST_SH} tools/check-ceilings.sh)
if(KEST_CHECKED)
  # What only the checking build can answer.
  foreach(part RANGE 1 4)
    kest_check(examples-${part} gate ${KEST_SH} tools/check-examples.sh ${part} 4)
  endforeach()
  foreach(part RANGE 1 4)
    kest_check(refusals-${part} gate ${KEST_SH} tools/check-refusals.sh ${part} 4)
  endforeach()
  kest_test(gate gate ${KEST_SH} tools/check.sh)
  # CI's Mac runs these two beside the fast ones: what they ask of files,
  # processes and time limits is each system's own.
  set_property(TEST gate commands APPEND PROPERTY LABELS macos)
  kest_check(declarations gate ${KEST_SH} tools/check-dead.sh)
  kest_check(doors gate ${KEST_SH} tools/check-doors.sh)
  kest_check(fuzzing gate ${KEST_SH} tools/check-fuzz.sh)
  # It begins no seed after 1,000 seconds, and one takes under two minutes on
  # the slowest runner, so this is a seed that hangs.
  set_tests_properties(fuzzing PROPERTIES TIMEOUT 1500)
endif()
# WebAssembly builds its own module from the sources with clang and wasi-libc,
# so every gate asks it, as the Makefile's did; KEST_WASM is the playground.
kest_check(wasm gate ${KEST_SH} tools/check-wasm.sh)
# The longest first, where nobody has measured them on this machine yet: one of
# them begun last runs on by itself when every other test is done.
foreach(long ceilings less twice edges backend gate passes-as-c-1 regressions-3)
  if(TEST ${long})
    set_tests_properties(${long} PROPERTIES COST 100)
  endif()
endforeach()
# Skipped where what they need is not on this machine and CI is not set: the
# WebAssembly tools for wasm, an enforced `ulimit -v` for ceilings, valgrind for
# growth and prices.
set_tests_properties(wasm ceilings growth prices PROPERTIES SKIP_RETURN_CODE 77)
