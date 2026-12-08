cmake_minimum_required(VERSION 3.19)

get_filename_component(RUNTIME_SOURCE "${CMAKE_CURRENT_LIST_DIR}/../../../runtime" ABSOLUTE)
file(READ "${RUNTIME_SOURCE}/package.json" RUNTIME_PACKAGE)
string(JSON NODE_VERSION GET "${RUNTIME_PACKAGE}" engines node)

# SHA-256 values from the official Node.js release SHASUMS256.txt.
if(NODE_VERSION STREQUAL "26.13.1" AND TARGET_PLATFORM STREQUAL "windows-x64")
  set(NODE_ARCH x64)
  set(NODE_SHA256 e2edda75bfb089654705cf65a13b58933bfd5f57148e8ebda916f58a2474f1f7)
elseif(NODE_VERSION STREQUAL "26.13.1" AND TARGET_PLATFORM STREQUAL "windows-arm64")
  set(NODE_ARCH arm64)
  set(NODE_SHA256 181ebe431b90787113a9e4fc80d38ce86d37888a353a0386de44d2872e48cb97)
else()
  message(FATAL_ERROR "Missing official Node.js ${NODE_VERSION} checksum for ${TARGET_PLATFORM}.")
endif()

find_program(BUILD_NODE NAMES node.exe REQUIRED)
execute_process(
  COMMAND "${BUILD_NODE}" -p "process.versions.node"
  OUTPUT_VARIABLE BUILD_NODE_VERSION OUTPUT_STRIP_TRAILING_WHITESPACE
  COMMAND_ERROR_IS_FATAL ANY)
get_filename_component(BUILD_NODE_DIR "${BUILD_NODE}" DIRECTORY)
set(NPM_CLI "${BUILD_NODE_DIR}/node_modules/npm/bin/npm-cli.js")
if(NOT BUILD_NODE_VERSION STREQUAL NODE_VERSION OR NOT EXISTS "${NPM_CLI}")
  message(FATAL_ERROR "Use mise exec to build with Node.js ${NODE_VERSION} and its npm.")
endif()

set(NODE_RELEASE "node-v${NODE_VERSION}-win-${NODE_ARCH}")
set(NODE_ARCHIVE "${CACHE_DIR}/${NODE_RELEASE}.zip")
file(MAKE_DIRECTORY "${CACHE_DIR}")
# EXPECTED_HASH also checks an existing archive before deciding to download it.
file(DOWNLOAD "https://nodejs.org/dist/v${NODE_VERSION}/${NODE_RELEASE}.zip"
  "${NODE_ARCHIVE}" EXPECTED_HASH "SHA256=${NODE_SHA256}" TLS_VERIFY ON TIMEOUT 180)

set(STAGING_DIR "${CACHE_DIR}/stage")
file(REMOVE_RECURSE "${STAGING_DIR}")
file(MAKE_DIRECTORY "${STAGING_DIR}/runtime")
file(ARCHIVE_EXTRACT INPUT "${NODE_ARCHIVE}" DESTINATION "${STAGING_DIR}"
  PATTERNS "${NODE_RELEASE}/node.exe" "${NODE_RELEASE}/LICENSE"
    "${NODE_RELEASE}/npm.cmd" "${NODE_RELEASE}/npx.cmd"
    "${NODE_RELEASE}/node_modules/npm/*")
if(NOT EXISTS "${STAGING_DIR}/${NODE_RELEASE}/node_modules/npm/bin/npm-cli.js")
  message(FATAL_ERROR "The verified Node.js archive is missing bundled npm.")
endif()
set(RUNTIME_STAGE "${STAGING_DIR}/runtime")
configure_file("${RUNTIME_SOURCE}/package.json" "${RUNTIME_STAGE}/package.json" COPYONLY)
configure_file("${RUNTIME_SOURCE}/package-lock.json" "${RUNTIME_STAGE}/package-lock.json" COPYONLY)
execute_process(
  COMMAND "${BUILD_NODE}" "${NPM_CLI}" run build -- --outDir "${RUNTIME_STAGE}/dist"
  WORKING_DIRECTORY "${RUNTIME_SOURCE}" COMMAND_ERROR_IS_FATAL ANY)
execute_process(
  COMMAND "${BUILD_NODE}" "${NPM_CLI}" ci --omit=dev --ignore-scripts --no-audit --no-fund
    --os=win32 "--cpu=${NODE_ARCH}"
  WORKING_DIRECTORY "${RUNTIME_STAGE}" COMMAND_ERROR_IS_FATAL ANY)
execute_process(
  COMMAND "${BUILD_NODE}" "${CMAKE_CURRENT_LIST_DIR}/select-pi-sdk-bundle.mjs"
  WORKING_DIRECTORY "${RUNTIME_STAGE}" COMMAND_ERROR_IS_FATAL ANY)

file(REMOVE_RECURSE "${OUTPUT_DIR}/runtime")
file(REMOVE_RECURSE "${OUTPUT_DIR}/node_modules/npm")
file(INSTALL DESTINATION "${OUTPUT_DIR}" TYPE FILE
  FILES "${STAGING_DIR}/${NODE_RELEASE}/node.exe" "${STAGING_DIR}/${NODE_RELEASE}/npm.cmd"
    "${STAGING_DIR}/${NODE_RELEASE}/npx.cmd")
file(INSTALL DESTINATION "${OUTPUT_DIR}/node_modules" TYPE DIRECTORY
  FILES "${STAGING_DIR}/${NODE_RELEASE}/node_modules/npm")
file(INSTALL DESTINATION "${OUTPUT_DIR}" TYPE FILE
  FILES "${STAGING_DIR}/${NODE_RELEASE}/LICENSE" RENAME LICENSE.nodejs)
file(INSTALL DESTINATION "${OUTPUT_DIR}/runtime" TYPE FILE FILES "${RUNTIME_STAGE}/package.json")
file(INSTALL DESTINATION "${OUTPUT_DIR}/runtime" TYPE DIRECTORY
  FILES "${RUNTIME_STAGE}/dist" "${RUNTIME_STAGE}/node_modules")
file(REMOVE_RECURSE "${STAGING_DIR}")
