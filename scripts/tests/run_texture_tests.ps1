## Copyright 2026 Intel Corporation
## SPDX-License-Identifier: Apache-2.0

# Temporary: runs only the tests using 2D textures, first on GPU, then CPU
# to run:  ./run_texture_tests.ps1 <path to ospray source> [SKIP_GPU] [SKIP_CPU]
# a new folder is created called build_regression_tests with results

$osprayDir=$args[0]

$testGPU = $TRUE
$testCPU = $TRUE
foreach ($arg in $args) {
  if ($arg -eq "SKIP_GPU") {
    $testGPU = $FALSE
  }
  if ($arg -eq "SKIP_CPU") {
    $testCPU = $FALSE
  }
}

md build_regression_tests
cd build_regression_tests

$exitCode = 0

# try Ninja first
cmake -G Ninja $osprayDir/test_image_data
if ($LastExitCode) {
  cmake $osprayDir/test_image_data
  if ($LastExitCode) { $exitCode++ }
}
cmake --build . --config Release --target ospray_test_data
if ($LastExitCode) { $exitCode++ }

### Tests using textures
########################
$tex_filters="*/Texture2D.*"
$tex_filters+=":*/Texture2DTransform.*"
$tex_filters+=":*/Texture2DWrapMode.*"
$tex_filters+=":*/Texture2DMipMapping.*"
# test_pt_material_tex, test_pt_mix_tex, test_pt_principled_tex
$tex_filters+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/5"
$tex_filters+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/8"
$tex_filters+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/14"
$tex_filters+=":Texcoord/Interpolation.*"
$tex_filters+=":LightTexture/GeometricLight.*"
$tex_filters+=":*/HDRILight.*"
# map_maxDepth
$tex_filters+=":TestScenesMaxDepth/FromOsprayTestingMaxDepth.*"
$tex_filters+=":Renderers/DepthCompositeVolume.*"

### Excluded tests on GPU (subset of run_gpu_tests.ps1)
#########################
# Clipping unsupported
$gpu_excludes="TestScenesMaxDepth/FromOsprayTestingMaxDepth.test_scenes/1"
$gpu_excludes+=":TestScenesMaxDepth/FromOsprayTestingMaxDepth.test_scenes/2"
# Subdivision surfaces unsupported
$gpu_excludes+=":Texcoord/Interpolation.Interpolation/2"
$gpu_excludes+=":Texcoord/Interpolation.Interpolation/3"
# 'mix' material not supported on GPU (not practical to implement without fn ptr)
$gpu_excludes+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/8"
# Artifacts, Windows only (driver?)
$gpu_excludes+=":TestScenesPtMaterials/FromOsprayTesting.test_scenes/5"

$env:OIDN_VERBOSE="2"

if ($testGPU) {
  md failed-gpu
  $env:ONEAPI_DEVICE_SELECTOR="level_zero:*"
  ospTestSuite.exe --gtest_output=xml:tests-gpu.xml --baseline-dir=regression_test_baseline\ --failed-dir=failed-gpu --osp:load-modules=gpu --osp:device=gpu --gtest_filter="$tex_filters-$gpu_excludes" --own-SYCL
  if ($LastExitCode) { $exitCode++ }
  Remove-Item Env:ONEAPI_DEVICE_SELECTOR
}

if ($testCPU) {
  md failed-cpu
  ospTestSuite.exe --gtest_output=xml:tests-cpu.xml --baseline-dir=regression_test_baseline\ --failed-dir=failed-cpu --gtest_filter="$tex_filters"
  if ($LastExitCode) { $exitCode++ }
}

exit $exitCode
