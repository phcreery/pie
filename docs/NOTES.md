## Color

- https://yuhaozhu.com/blog/cmf.html
- https://medium.com/hipster-color-science/a-beginners-guide-to-colorimetry-401f1830b65a
- https://ekunazanu.foo/lab/quantifying-colour/
- https://hg2dc.com/
- https://github.com/jedypod/mucolor
- https://github.com/colour-science/colour
- https://github.com/dkryaklin/colordx

## Raw Processing

- https://rcsumner.net/raw_guide/RAWguide.pdf
- https://www.odelama.com/photo/Developing-a-RAW-Photo-by-hand/
- https://www.odelama.com/photo/Developing-a-RAW-Photo-by-hand/Developing-a-RAW-Photo-by-hand_Part-2/
- strollswithmydog
  - https://www.strollswithmydog.com/raw-data-physical-units/
  - https://www.strollswithmydog.com/linear-color-transforms/
- https://discuss.pixls.us/t/article-color-management-in-raw-processing/11521
- https://jo.dreggn.org/2019_sigmoid.pdf
- https://www.spiedigitallibrary.org/journals/optical-engineering/volume-59/issue-11/110801/Color-conversion-matrices-in-digital-cameras-a-tutorial/10.1117/1.OE.59.11.110801.full

### Camera Calibration

- https://www.dxomark.com/Cameras/Nikon/D7100---Measurements
- https://torger.se/anders/dcamprof.html
  - https://torger.se/anders/photography/camera-profiling.html\
- Series by Glenn Butcher
  - https://discuss.pixls.us/t/the-quest-for-good-color-1-spectral-sensitivity-functions-ssfs-and-camera-profiles/18002/11
  - https://discuss.pixls.us/t/the-quest-for-good-color-2-spectral-profiles-on-the-cheap/18286
  - https://discuss.pixls.us/t/the-quest-for-good-color-3-how-close-can-it8-come-to-ssf/18689
- https://openaccess.thecvf.com/content_iccv_workshops_2013/W25/papers/Prasad_Quick_Approximation_of_2013_ICCV_paper.pdf
- https://color-lab-eilat.github.io/Spectral-sensitivity-estimation-web/

### WB/CCT/CAT

- https://www.energy.gov/cmei/ssl/articles/modifications-robertson-method-calculating-correlated-color-temperature-improve
- https://jo.dreggn.org/vkdt/src/pipe/modules/colour/readme.html
- https://photo.stackexchange.com/questions/122251/how-do-color-values-change-mathematically-as-you-change-temperature-and-tint
- https://colour-hdri.readthedocs.io/en/v0.1.2/colour_hdri.models.dng.html
- https://github.com/colour-science/colour-hdri/blob/master/colour_hdri/examples/examples_adobe_dng_sdk_colour_processing.ipynb
- https://discuss.pixls.us/t/confused-about-d50-d65-and-cct-in-white-balance-and-color-calibration-modules/37293/10
- https://ansel.photos/en/resources/white-balances/#fnref:2
- https://jackchou00.com/en/posts/cat16-reversibility/

- https://docs.darktable.org/usermanual/development/en/module-reference/processing-modules/color-calibration/
- https://docs.darktable.org/usermanual/development/en/module-reference/processing-modules/white-balance/

- https://discuss.pixls.us/t/white-balance-vs-color-calibration/57795/13
- https://discuss.pixls.us/t/color-calibration-white-balance/57859/2
- https://ansel.photos/en/resources/white-balances/#real-life-pictures-have-more-than-one-illuminant
- https://ansel.photos/en/doc/views/darkroom/modules/color-calibration/
- https://yuhaozhu.com/blog/chromatic-adaptation.html

### Camera and Lens

- https://ciechanow.ski/cameras-and-lenses/
- https://exiv2.org/
- https://lensfun.github.io/

### Display Transform

- https://chrisbrejon.com/articles/what-makes-a-good-picture-formation/
- https://blog.selfshadow.com/publications/s2025-shading-course/pdi/supplemental/gt7_tone_mapping.cpp
  - https://blog.selfshadow.com/publications/s2025-shading-course/#course_content
- AgX
  - https://allenwp.com/blog/2025/05/29/allenwp-tonemapping-curve/
  - https://iolite-engine.com/blog_posts/minimal_agx_implementation
  - https://github.com/EaryChow/AgX_LUT_Gen/blob/main/AgXBaseRec2020.py
  - https://github.com/sobotka/AgX-S2O3
  - according to sobotka, " Curves are Meaningless … The original sigmoidal curve within this repository was originally authored by Jed Smith. It can be swapped out with anything that patterns a general sigmoidal response in theory."
    - https://github.com/sobotka/AgX-S2O3?tab=readme-ov-file#curves-are-meaningless

### vkdt

- https://github.com/techandy32/vkdt/tree/master/wiki

#### order of operations

```
// Order of Operations:
// dt_graph_run_modules
// - modify_roi_out
// - modify_roi_in
// - create_nodes
//   - module.create_nodes() called here
//   - handles bypassing disabled nodes
// - init_connector_images
//   - // only allocate memory for output connectors ("write" or "source" types)
//
// dt_graph_run_nodes_allocate     (potentially free/re-allocate memory, create buffers, images, image_views, and descriptor sets)
// - 1. alloc_outputs()  allocate output buffers and create compute shaders for each node
// - 2. alloc_outputs2() bind_buffers_to_memory (vkBindImageMemory)
// - 3. alloc_outputs3() create_descriptor_sets for each node
// dt_graph_run_nodes_upload       (upload all source data to staging memory) (read_source called here)
// dt_graph_run_modules_upload_uniforms
// dt_graph_run_nodes_record_cmd
// (submit queue)
// dt_graph_run_nodes_download     (download sink data from GPU to CPU)
```

- Module
  - /// vkdt dt_module_t https://github.com/hanatos/vkdt/blob/632165bb3cf7d653fa322e3ffc023bdb023f5e87/src/pipe/module.h#L107
  - /// vkdt dt_module_so_t https://github.com/hanatos/vkdt/blob/632165bb3cf7d653fa322e3ffc023bdb023f5e87/src/pipe/global.h#L62

- Node
  - // vkdt dt_node_t https://github.com/hanatos/vkdt/blob/632165bb3cf7d653fa322e3ffc023bdb023f5e87/src/pipe/node.h#L19

## Pano

- https://hugin.sourceforge.io/download/
- https://github.com/krupkat/xpano
- https://github.com/stanleyedward/panorama-image-stitching
- https://github.com/deepanshut041/feature-detection
- https://opencv24-python-tutorials.readthedocs.io/en/latest/py_tutorials/py_feature2d/py_table_of_contents_feature2d/py_table_of_contents_feature2d.html
- https://mikhail-kennerley.medium.com/a-comparison-of-sift-surf-and-orb-on-opencv-59119b9ec3d0
- SIFT (Scale-Invariant Feature Transform, 2004) [Patent expired in 2020]
- PopSift (SIFT algorithm in CUDA, 2018)
  - https://github.com/alicevision/popsift
- SURF (Speeded Up Robust Features, 2006, 2008) [Patented]
  - Patent: https://worldwide.espacenet.com/publicationDetails/biblio?CC=US&NR=2009238460A1&KC=A1&FT=D&ND=&date=20090924&DB=&locale=en_EP
  - https://en.wikipedia.org/wiki/Speeded_up_robust_features
  - Paper: https://people.ee.ethz.ch/~surf/eccv06.pdf
  - https://github.com/herbertbay/SURF
  - http://www.vision.ee.ethz.ch/~surf
- Speeded Up SURF or gpusurf (2010)
  - https://asrl.utias.utoronto.ca/code/gpusurf/
  - Paper: https://people.xiph.org/~tterribe/pubs/gpusurf.pdf
  - https://github.com/phcreery/vkdt/tree/align_surf
  - https://github.com/deepanshut041/feature-detection/tree/master/surf
- ORB (Orientated FAST and Robust BRIEF, 2011)
  - Paper: https://ieeexplore.ieee.org/stamp/stamp.jsp?tp=&arnumber=6126544
  - https://en.wikipedia.org/wiki/Oriented_FAST_and_rotated_BRIEF
  - https://github.com/opencv/opencv/blob/5.x/modules/features/src/orb.cpp
  - https://github.com/ImranNawar/orb_feature_descriptor
  - https://github.com/Accustomer/CUDA-ORB
  - https://github.com/deepanshut041/feature-detection/blob/master/orb/README.md

## spektrafilm

- https://piratenpanda.github.io/spektrafilm-stock-repo/
  - https://github.com/piratenpanda/spektrafilm-stock-repo

## Misc

- https://github.com/phcreery/hdr-imaging
- https://github.com/phcreery/ssftools_zig
- https://www.photonstophotos.net/

## Gpu

- https://mbty.fr/blog/gpu/compute

## UI

- Currently
  - https://github.com/floooh/sokol-zig
  - https://github.com/floooh/dcimgui
  - https://github.com/floooh/sokol-zig-imgui-sample
- https://github.com/knots-ui/knots
  - https://codeberg.org/shahwali/knots
- https://codeberg.org/Games-by-Mason/dear_imgui_zig
- https://github.com/yappologistic/CUI sloppy, not good
- https://github.com/vercel-labs/native
- https://github.com/fizzyedit/fizzy
  - https://github.com/david-vanderson/dvui
- https://github.com/graphl-tech/dvui-node-graph
- https://github.com/zig-gamedev/zgui
  - has plots, knobs, node graph,
  - https://github.com/thedmd/imgui-node-editor/issues/336
- https://github.com/pthom/imgui-node-editor/
  - https://imgui-bundle.pages.dev/explorer/#demo/demo_node_editor_image_pipeline

## Zig

- Image Loaders
  - LibRaw [used by darktable]
  - rawspeed [used by darktable]
  - rawloader [used by vkdt]

- gpu
  - https://codeberg.org/Games-by-Mason/mr_gpu
  - https://code.hexops.org/hexops/mach/src/branch/main/src/sysgpu/gpu_allocator.zig

- wgpu bindings
  - as of 08-Sep-2025, sokol allows for webgpu on native
  - https://git.bouvais.lu/adrien/zig-wgpu
  - https://codeberg.org/Silverclaw/zig-wgpu-native
  - https://github.com/bronter/wgpu_native_zig
    - https://github.com/carrot-sticks/wgpu_native_zig
  - https://codeberg.org/shahwali/wgpu-zig

- dawn bindings
  - https://github.com/zig-gamedev/zgpu
    - "error: not an ELF file while parsing libzdawn.a" https://github.com/zig-gamedev/zgpu/issues/22
    - 0.17.0 https://github.com/zig-gamedev/zgpu/pull/29
    - https://github.com/zig-gamedev/zig-gamedev/
    - https://github.com/a-day-old-bagel/zgpu
  - https://github.com/akunaakwei/zig-dawn
  - Note: dawn provides a couple pre-compiled static libs, but the linux does not work since it is compiled with gnu, and according to a llm:

- wgpu-native & dawn bindings: https://codeberg.org/scriblz/wgpuz

- Shader stuff
  - https://codeberg.org/Games-by-Mason/mr_glsl
  - https://codeberg.org/Mr_Nobody/HowToVulkan_zig
  - https://codeberg.org/andrewkraevskii/howtovulkan-zig

- Zig spirv backend
  - https://alichraghi.github.io/blog/zig-gpu/
  - https://gist.github.com/alichraghi/cc4b1db0a0a556de4f85cf06f0e7a400
  - https://github.com/snektron/shallenge/
  - https://codeberg.org/shahwali/knots/src/branch/main/src/gpu/backend/vulkan/shaders
    - embedSpirV() in https://codeberg.org/shahwali/knots/src/branch/main/build.zig
    - and https://codeberg.org/shahwali/knots/src/branch/main/src/render/shaders.zig
  - https://github.com/q-uint/molten-zig
  - https://codeberg.org/7Games/zig-sdl3/src/branch/master-gpu/gpu_examples/shaders/zig
    - see compileZigToSpirv() for
    - dynamic imports of shaders: https://codeberg.org/7Games/zig-sdl3/src/branch/master-gpu/build/shaders.zig
  - https://codeberg.org/ziglang/zig/src/branch/master/lib/std/spirv.zig
  - https://codeberg.org/ziglang/zig/src/branch/master/test/cases/callconv_spirv.zig
  - https://codeberg.org/ziglang/zig/src/branch/master/test/cases/image_sampling_spirv.zig
  - https://codeberg.org/andrewrk/daw/src/branch/main/src/shaders/ui.zig

  - sokol: currently there's no way to get the data back to the CPU ... but we can create and injecting the storage buffer ourself
    - https://github.com/floooh/sokol/issues/1246
    - https://github.com/floooh/sokol/pull/1326

- math
  - comtime math: https://codeberg.org/InKryption/comath
    - https://github.com/ymndoseijin/zilliam
  - https://codeberg.org/ziglang/zig/src/branch/master/lib/std/math.zig
  - https://github.com/zig-gamedev/zmath (more for gamedev but good support. add functions have anytype, has swizzle, top-level function calls)
  - https://codeberg.org/grius/zm/ (barebones)
  - https://github.com/muhammad-fiaz/num.zig (ew)
  - https://github.com/ziglibs/zlm (good abstraction, has swizzle)
  - https://gitlab.com/mass4org/mega4/math-3d/ (3D/physical primitives and functions)

- python bindings
  - https://codeberg.org/frmdstryr/py.zig
  - https://github.com/pyozig/PyOZ

- Examples
  - https://github.com/riverwm/river/
    - files are structs
    - one global allocator, similar to C
    - interfaces with external c dependencies
  - https://github.com/tigerbeetle/tigerbeetle/
    - Construct larger structs in-place by passing an out pointer during initialization.
    - https://github.com/tigerbeetle/tigerbeetle/blob/5b485508373f5eed99cb52a75ec692ec569a6990/docs/TIGER_STYLE.md#cache-invalidation
    - large build.zig
  - https://github.com/foxnne/pixi
  - https://github.com/fizzyedit/fizzy
  - https://github.com/ghostty-org/ghostty
  - https://github.com/karlseguin/zul

- Documentation
  - style standards: https://github.com/tigerbeetle/tigerbeetle/blob/main/docs/TIGER_STYLE.md
  - Interfaces in zig
    - ["raw doggin' interfaces"](https://www.youtube.com/watch?v=ZOllg8C3ows): https://www.openmymind.net/Zig-Interfaces/
    - https://github.com/permutationlock/ztrait
    - https://github.com/permutationlock/zimpl
    - https://github.com/nilslice/zig-interface
    - https://github.com/yglcode/zig_interfaces
    - https://williamw520.github.io/2025/07/13/zig-interface-revisited.html
  - https://ziggit.dev/t/convention-for-init-deinit/4865/2
  - [Zig cheatsheet](https://gist.github.com/jdmichaud/b75ee234bfa87283a6337e06a3b70767)
  - https://matklad.github.io/2025/08/16/reserve-first.html
