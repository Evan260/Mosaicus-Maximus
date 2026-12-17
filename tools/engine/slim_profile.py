# The SCons settings of the trimmed Windows export template Mosaicus Maximus ships with (tools/engine/slim.windows.template_release.x86_64.exe).
# The template is built in Farmus Maximus by its tools/engine/build_template.py from tools/engine/farmus_profile.py, which matches this
# file, and copied here from Farmus Maximus's tools/engine/bin/farmus.windows.template_release.x86_64.exe. It covers 2D drawn with the
# Compatibility (OpenGL) renderer, sound in Ogg, MP3 and WAV, fonts, particles and the window features
# of the desktop strip. Everything left out is unused by the game.

target = "template_release"
arch = "x86_64"
optimize = "size"
lto = "full"
debug_symbols = "no"

# No 3D, physics, navigation or XR: the game is drawn in 2D and moves nothing with physics.
disable_3d = "yes"
disable_physics_2d = "yes"
disable_physics_3d = "yes"
disable_navigation_2d = "yes"
disable_navigation_3d = "yes"
disable_xr = "yes"

# Only the Compatibility renderer, which the project uses; the Vulkan and Direct3D 12 drivers are most of the size.
vulkan = "no"
d3d12 = "no"
use_volk = "no"
opengl3 = "yes"

# TLS stays, since the play stats go to slowsundaygames.com over HTTPS.
module_mbedtls_enabled = "yes"

# Screen-reader support for engine interfaces, which this pixel-art interface does not use.
accesskit = "no"

# The advanced text server stays, as the simpler one drops the pixel fonts' kerning; Graphite serves only fonts with Graphite tables, which these lack.
graphite = "no"

module_astcenc_enabled = "no"
module_basis_universal_enabled = "no"
module_betsy_enabled = "no"
module_bcdec_enabled = "no"
module_bmp_enabled = "no"
module_camera_enabled = "no"
module_csg_enabled = "no"
module_cvtt_enabled = "no"
module_dds_enabled = "no"
module_enet_enabled = "no"
module_etcpak_enabled = "no"
module_fbx_enabled = "no"
module_glslang_enabled = "no"
module_gltf_enabled = "no"
module_godot_physics_2d_enabled = "no"
module_godot_physics_3d_enabled = "no"
module_gridmap_enabled = "no"
module_hdr_enabled = "no"
module_interactive_music_enabled = "no"
module_jolt_physics_enabled = "no"
module_jpg_enabled = "no"
module_jsonrpc_enabled = "no"
module_ktx_enabled = "no"
module_lightmapper_rd_enabled = "no"
module_meshoptimizer_enabled = "no"
module_mobile_vr_enabled = "no"
module_msdfgen_enabled = "no"
module_multiplayer_enabled = "no"
module_navigation_2d_enabled = "no"
module_navigation_3d_enabled = "no"
module_noise_enabled = "no"
module_objectdb_profiler_enabled = "no"
module_openxr_enabled = "no"
module_raycast_enabled = "no"
module_regex_enabled = "no"
module_text_server_fb_enabled = "no"
module_tga_enabled = "no"
module_theora_enabled = "no"
module_tinyexr_enabled = "no"
module_upnp_enabled = "no"
module_vhacd_enabled = "no"
module_visual_shader_enabled = "no"
module_webrtc_enabled = "no"
module_websocket_enabled = "no"
module_webxr_enabled = "no"
module_xatlas_unwrap_enabled = "no"
module_zip_enabled = "no"
