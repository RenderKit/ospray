#!/bin/bash
## Copyright 2026 Intel Corporation
## SPDX-License-Identifier: Apache-2.0

# Temporary: runs only the tests using 2D textures, first on GPU, then CPU
# to run:  ./run_texture_tests.sh <path to ospray source> [SKIP_GPU] [SKIP_CPU]
# a new folder is created called build_regression_tests with results

if [ -z "$1" ]; then
  echo "usage: run_texture_tests.sh <OSPRAY_SOURCE_DIR> [SKIP_GPU] [SKIP_CPU]"
  exit -1
fi

SOURCEDIR=$([[ $1 = /* ]] && echo "$1" || echo "$PWD/${1#./}")

TEST_GPU=true
TEST_CPU=true
for arg in "$@"; do
  case $arg in
    SKIP_GPU) unset TEST_GPU ;;
    SKIP_CPU) unset TEST_CPU ;;
  esac
done

mkdir build_regression_tests
cd build_regression_tests

exitCode=0

cmake "${SOURCEDIR}/test_image_data"
let exitCode+=$?
export CMAKE_BUILD_PARALLEL_LEVEL=32
cmake --build . --target ospray_test_data
let exitCode+=$?

### Tests using textures
########################
tex_filters="*/Texture2D.*"
tex_filters+=":*/Texture2DTransform.*"
tex_filters+=":*/Texture2DWrapMode.*"
tex_filters+=":*/Texture2DMipMapping.*"
# test_pt_material_tex, test_pt_mix_tex, test_pt_principled_tex
tex_filters+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/5"
tex_filters+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/8"
tex_filters+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/14"
tex_filters+=":Texcoord/Interpolation.*"
tex_filters+=":LightTexture/GeometricLight.*"
tex_filters+=":*/HDRILight.*"
# map_maxDepth
tex_filters+=":TestScenesMaxDepth/FromOsprayTestingMaxDepth.*"
tex_filters+=":Renderers/DepthCompositeVolume.*"

### Excluded tests on GPU (subset of run_gpu_tests.sh)
#########################
# Clipping unsupported
gpu_excludes="TestScenesMaxDepth/FromOsprayTestingMaxDepth.test_scenes/1"
gpu_excludes+=":TestScenesMaxDepth/FromOsprayTestingMaxDepth.test_scenes/2"
# Subdivision surfaces unsupported
gpu_excludes+=":Texcoord/Interpolation.Interpolation/2"
gpu_excludes+=":Texcoord/Interpolation.Interpolation/3"
# 'mix' material not supported on GPU (not practical to implement without fn ptr)
gpu_excludes+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/8"

export OIDN_VERBOSE=2

if [ $TEST_GPU ]; then
  mkdir failed-gpu
  ONEAPI_DEVICE_SELECTOR=level_zero:* ospTestSuite --gtest_output=xml:tests-gpu.xml --baseline-dir=regression_test_baseline/ --failed-dir=failed-gpu --osp:load-modules=gpu --osp:device=gpu --gtest_filter="$tex_filters-$gpu_excludes" --own-SYCL
  let exitCode+=$?
fi

if [ $TEST_CPU ]; then
  mkdir failed-cpu
  ospTestSuite --gtest_output=xml:tests-cpu.xml --baseline-dir=regression_test_baseline/ --failed-dir=failed-cpu --gtest_filter="$tex_filters"
  let exitCode+=$?
fi

exit $exitCode
