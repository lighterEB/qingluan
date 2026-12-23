cmake_minimum_required(VERSION 3.19)
get_filename_component(RUNTIME_SOURCE "${CMAKE_CURRENT_LIST_DIR}/../../../runtime" ABSOLUTE)
find_program(BUILD_BUN NAMES bun.exe REQUIRED)
execute_process(COMMAND "${BUILD_BUN}" -p "'windows-' + process.arch"
  OUTPUT_VARIABLE NATIVE_TARGET OUTPUT_STRIP_TRAILING_WHITESPACE
  COMMAND_ERROR_IS_FATAL ANY)
if(NOT TARGET_PLATFORM STREQUAL NATIVE_TARGET)
  message(FATAL_ERROR "Expected native Bun for ${TARGET_PLATFORM}, got ${NATIVE_TARGET}")
endif()
execute_process(COMMAND "${BUILD_BUN}" run build
  WORKING_DIRECTORY "${RUNTIME_SOURCE}" COMMAND_ERROR_IS_FATAL ANY)
set(DIST "${RUNTIME_SOURCE}/dist")
file(GLOB LICENSES "${DIST}/LICENSE*")
# 清理旧打包脚本留在 Flutter 构建目录的文件，不接触安装目录或用户数据。
file(REMOVE_RECURSE "${OUTPUT_DIR}/runtime" "${OUTPUT_DIR}/node_modules/npm")
file(REMOVE "${OUTPUT_DIR}/node.exe" "${OUTPUT_DIR}/npm.cmd" "${OUTPUT_DIR}/npx.cmd" "${OUTPUT_DIR}/LICENSE.nodejs")
file(INSTALL DESTINATION "${OUTPUT_DIR}/runtime" TYPE FILE FILES
  "${DIST}/qingluan-runtime.exe" "${DIST}/photon_rs_bg.wasm" "${DIST}/package.json" ${LICENSES})
