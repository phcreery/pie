// C ABI for pthom/imgui-node-editor.
//
// Zig cannot call C++ directly, so this file exposes the subset of the editor
// the app uses as flat extern "C" functions. It must include Dear ImGui's C++
// header, never cimgui.h: the two declare the same types differently and
// cannot share a translation unit. Both sides still operate on the one ImGui
// context created by sokol-imgui.

#include <imgui.h>
#include <imgui_node_editor.h>

#include <cstdint>
#include <vector>

namespace ed = ax::NodeEditor;

extern "C" {

struct pne_config {
    ed::Config value;
};

// ---------------------------------------------------------------------------
// Context and config
// ---------------------------------------------------------------------------

pne_config* pne_config_create() { return new pne_config(); }
void pne_config_destroy(pne_config* cfg) { delete cfg; }

void pne_config_set_settings_file(pne_config* cfg, const char* path) { cfg->value.SettingsFile = path; }
void pne_config_set_canvas_size_mode(pne_config* cfg, int mode) { cfg->value.CanvasSizeMode = static_cast<ed::CanvasSizeMode>(mode); }
void pne_config_set_mouse_buttons(pne_config* cfg, int drag, int select, int navigate, int context) {
    cfg->value.DragButtonIndex = drag;
    cfg->value.SelectButtonIndex = select;
    cfg->value.NavigateButtonIndex = navigate;
    cfg->value.ContextMenuButtonIndex = context;
}
void pne_config_set_smooth_zoom(pne_config* cfg, bool enabled, float power) {
    cfg->value.EnableSmoothZoom = enabled;
    cfg->value.SmoothZoomPower = power;
}
void pne_config_set_force_content_width(pne_config* cfg, bool enabled, float min_width_em) {
    cfg->value.ForceWindowContentWidthToNodeWidth = enabled;
    cfg->value.NodeMinContentWidth = min_width_em;
}

ed::EditorContext* pne_create_editor(const pne_config* cfg) { return ed::CreateEditor(&cfg->value); }
void pne_destroy_editor(ed::EditorContext* ctx) { ed::DestroyEditor(ctx); }
void pne_set_current_editor(ed::EditorContext* ctx) { ed::SetCurrentEditor(ctx); }
ed::EditorContext* pne_get_current_editor() { return ed::GetCurrentEditor(); }

// ---------------------------------------------------------------------------
// Frame
// ---------------------------------------------------------------------------

void pne_begin(const char* id, float width, float height) { ed::Begin(id, ImVec2(width, height)); }
void pne_end() { ed::End(); }
void pne_navigate_to_content(float duration) { ed::NavigateToContent(duration); }
void pne_navigate_to_selection(bool zoom_in, float duration) { ed::NavigateToSelection(zoom_in, duration); }
void pne_suspend() { ed::Suspend(); }
void pne_resume() { ed::Resume(); }
bool pne_is_suspended() { return ed::IsSuspended(); }
bool pne_is_active() { return ed::IsActive(); }

// ---------------------------------------------------------------------------
// Nodes
// ---------------------------------------------------------------------------

void pne_begin_node(uintptr_t id) { ed::BeginNode(ed::NodeId(id)); }
void pne_end_node() { ed::EndNode(); }
void pne_set_next_node_min_content_width(float width_em) { ed::SetNextNodeMinContentWidth(width_em); }
void pne_set_node_position(uintptr_t id, float x, float y) { ed::SetNodePosition(ed::NodeId(id), ImVec2(x, y)); }
void pne_get_node_position(uintptr_t id, float* x, float* y) {
    const auto p = ed::GetNodePosition(ed::NodeId(id));
    *x = p.x;
    *y = p.y;
}
void pne_get_node_size(uintptr_t id, float* width, float* height) {
    const auto s = ed::GetNodeSize(ed::NodeId(id));
    *width = s.x;
    *height = s.y;
}
void pne_set_node_z_position(uintptr_t id, float z) { ed::SetNodeZPosition(ed::NodeId(id), z); }
float pne_get_node_z_position(uintptr_t id) { return ed::GetNodeZPosition(ed::NodeId(id)); }
void pne_center_node_on_screen(uintptr_t id) { ed::CenterNodeOnScreen(ed::NodeId(id)); }
void pne_group(float width, float height) { ed::Group(ImVec2(width, height)); }

// ---------------------------------------------------------------------------
// Pins
// ---------------------------------------------------------------------------

void pne_begin_pin(uintptr_t id, int kind) { ed::BeginPin(ed::PinId(id), static_cast<ed::PinKind>(kind)); }
void pne_end_pin() { ed::EndPin(); }
bool pne_pin_had_any_links(uintptr_t id) { return ed::PinHadAnyLinks(ed::PinId(id)); }

// ---------------------------------------------------------------------------
// Links
// ---------------------------------------------------------------------------

bool pne_link(uintptr_t id, uintptr_t start, uintptr_t end, float r, float g, float b, float a, float thickness) {
    return ed::Link(ed::LinkId(id), ed::PinId(start), ed::PinId(end), ImVec4(r, g, b, a), thickness);
}
void pne_flow(uintptr_t id, int direction) { ed::Flow(ed::LinkId(id), static_cast<ed::FlowDirection>(direction)); }

// ---------------------------------------------------------------------------
// Create
// ---------------------------------------------------------------------------

bool pne_begin_create(float r, float g, float b, float a, float thickness) {
    return ed::BeginCreate(ImVec4(r, g, b, a), thickness);
}
bool pne_query_new_link(uintptr_t* start, uintptr_t* end) {
    ed::PinId a, b;
    const bool result = ed::QueryNewLink(&a, &b);
    *start = result ? a.Get() : 0;
    *end = result ? b.Get() : 0;
    return result;
}
bool pne_query_new_node(uintptr_t* pin) {
    ed::PinId p;
    const bool result = ed::QueryNewNode(&p);
    *pin = result ? p.Get() : 0;
    return result;
}
static ImVec4 resolve_link_color(float r, float g, float b, float a) {
    // BeginCreate()/Link() treat a zero alpha as "use the theme's text color".
    // AcceptNewItem()/RejectNewItem() do not: passing the raw zero-alpha color
    // there makes the in-progress link disappear as soon as it snaps to a pin.
    ImVec4 color(r, g, b, a);
    if (color.w == 0.0f) color = ImGui::GetStyleColorVec4(ImGuiCol_Text);
    return color;
}

bool pne_accept_new_item(float r, float g, float b, float a, float thickness) {
    return ed::AcceptNewItem(resolve_link_color(r, g, b, a), thickness);
}
void pne_reject_new_item(float r, float g, float b, float a, float thickness) {
    ed::RejectNewItem(resolve_link_color(r, g, b, a), thickness);
}
void pne_end_create() { ed::EndCreate(); }

// ---------------------------------------------------------------------------
// Delete
// ---------------------------------------------------------------------------

bool pne_begin_delete() { return ed::BeginDelete(); }
bool pne_query_deleted_link(uintptr_t* link, uintptr_t* start, uintptr_t* end) {
    ed::LinkId l;
    ed::PinId a, b;
    const bool result = ed::QueryDeletedLink(&l, &a, &b);
    *link = result ? l.Get() : 0;
    *start = result ? a.Get() : 0;
    *end = result ? b.Get() : 0;
    return result;
}
bool pne_query_deleted_node(uintptr_t* node) {
    ed::NodeId n;
    const bool result = ed::QueryDeletedNode(&n);
    *node = result ? n.Get() : 0;
    return result;
}
bool pne_accept_deleted_item(bool delete_dependencies) { return ed::AcceptDeletedItem(delete_dependencies); }
void pne_reject_deleted_item() { ed::RejectDeletedItem(); }
void pne_end_delete() { ed::EndDelete(); }
bool pne_delete_node(uintptr_t id) { return ed::DeleteNode(ed::NodeId(id)); }
bool pne_delete_link(uintptr_t id) { return ed::DeleteLink(ed::LinkId(id)); }

// ---------------------------------------------------------------------------
// Selection
// ---------------------------------------------------------------------------

bool pne_has_selection_changed() { return ed::HasSelectionChanged(); }
int pne_selected_object_count() { return ed::GetSelectedObjectCount(); }
int pne_get_selected_nodes(uintptr_t* nodes, int capacity) {
    if (capacity <= 0) return 0;
    std::vector<ed::NodeId> tmp(static_cast<size_t>(capacity));
    const int count = ed::GetSelectedNodes(tmp.data(), capacity);
    for (int i = 0; i < count; ++i) nodes[i] = tmp[static_cast<size_t>(i)].Get();
    return count;
}
int pne_get_selected_links(uintptr_t* links, int capacity) {
    if (capacity <= 0) return 0;
    std::vector<ed::LinkId> tmp(static_cast<size_t>(capacity));
    const int count = ed::GetSelectedLinks(tmp.data(), capacity);
    for (int i = 0; i < count; ++i) links[i] = tmp[static_cast<size_t>(i)].Get();
    return count;
}
bool pne_is_node_selected(uintptr_t id) { return ed::IsNodeSelected(ed::NodeId(id)); }
bool pne_is_link_selected(uintptr_t id) { return ed::IsLinkSelected(ed::LinkId(id)); }
void pne_clear_selection() { ed::ClearSelection(); }
void pne_select_node(uintptr_t id, bool append) { ed::SelectNode(ed::NodeId(id), append); }
void pne_select_link(uintptr_t id, bool append) { ed::SelectLink(ed::LinkId(id), append); }
void pne_deselect_node(uintptr_t id) { ed::DeselectNode(ed::NodeId(id)); }
void pne_deselect_link(uintptr_t id) { ed::DeselectLink(ed::LinkId(id)); }

// ---------------------------------------------------------------------------
// Hover and context menus
// ---------------------------------------------------------------------------

uintptr_t pne_hovered_node() { return ed::GetHoveredNode().Get(); }
uintptr_t pne_hovered_pin() { return ed::GetHoveredPin().Get(); }
uintptr_t pne_hovered_link() { return ed::GetHoveredLink().Get(); }

bool pne_show_node_context_menu(uintptr_t* id) {
    ed::NodeId n;
    const bool result = ed::ShowNodeContextMenu(&n);
    *id = result ? n.Get() : 0;
    return result;
}
bool pne_show_pin_context_menu(uintptr_t* id) {
    ed::PinId p;
    const bool result = ed::ShowPinContextMenu(&p);
    *id = result ? p.Get() : 0;
    return result;
}
bool pne_show_link_context_menu(uintptr_t* id) {
    ed::LinkId l;
    const bool result = ed::ShowLinkContextMenu(&l);
    *id = result ? l.Get() : 0;
    return result;
}
bool pne_show_background_context_menu() { return ed::ShowBackgroundContextMenu(); }

// ---------------------------------------------------------------------------
// Coordinates and view
// ---------------------------------------------------------------------------

void pne_screen_to_canvas(float* x, float* y) {
    const auto p = ed::ScreenToCanvas(ImVec2(*x, *y));
    *x = p.x;
    *y = p.y;
}
void pne_canvas_to_screen(float* x, float* y) {
    const auto p = ed::CanvasToScreen(ImVec2(*x, *y));
    *x = p.x;
    *y = p.y;
}
void pne_get_mouse_pos_on_canvas(float* x, float* y) {
    const auto p = ed::GetMousePosOnCanvas();
    *x = p.x;
    *y = p.y;
}
float pne_get_zoom() { return ed::GetZoom(); }
void pne_set_zoom(float zoom) { ed::SetZoom(zoom); }
bool pne_is_navigating() { return ed::IsNavigating(); }

// ---------------------------------------------------------------------------
// Style
// ---------------------------------------------------------------------------

void pne_style_set_color(int index, float r, float g, float b, float a) {
    if (index < 0 || index >= ed::StyleColor_Count) return;
    ed::GetStyle().Colors[index] = ImVec4(r, g, b, a);
}

void pne_style_set_float(int index, float value) {
    auto& style = ed::GetStyle();
    switch (index) {
        case ed::StyleVar_NodeRounding: style.NodeRounding = value; break;
        case ed::StyleVar_NodeBorderWidth: style.NodeBorderWidth = value; break;
        case ed::StyleVar_HoveredNodeBorderWidth: style.HoveredNodeBorderWidth = value; break;
        case ed::StyleVar_SelectedNodeBorderWidth: style.SelectedNodeBorderWidth = value; break;
        case ed::StyleVar_HoveredNodeBorderOffset: style.HoverNodeBorderOffset = value; break;
        case ed::StyleVar_SelectedNodeBorderOffset: style.SelectedNodeBorderOffset = value; break;
        case ed::StyleVar_PinRounding: style.PinRounding = value; break;
        case ed::StyleVar_PinBorderWidth: style.PinBorderWidth = value; break;
        case ed::StyleVar_LinkStrength: style.LinkStrength = value; break;
        case ed::StyleVar_ScrollDuration: style.ScrollDuration = value; break;
        case ed::StyleVar_FlowMarkerDistance: style.FlowMarkerDistance = value; break;
        case ed::StyleVar_FlowSpeed: style.FlowSpeed = value; break;
        case ed::StyleVar_FlowDuration: style.FlowDuration = value; break;
        case ed::StyleVar_PinCorners: style.PinCorners = value; break;
        case ed::StyleVar_PinRadius: style.PinRadius = value; break;
        case ed::StyleVar_PinArrowSize: style.PinArrowSize = value; break;
        case ed::StyleVar_PinArrowWidth: style.PinArrowWidth = value; break;
        case ed::StyleVar_GroupRounding: style.GroupRounding = value; break;
        case ed::StyleVar_GroupBorderWidth: style.GroupBorderWidth = value; break;
        case ed::StyleVar_HighlightConnectedLinks: style.HighlightConnectedLinks = value; break;
        case ed::StyleVar_SnapLinkToPinDir: style.SnapLinkToPinDir = value; break;
        default: break;
    }
}

void pne_style_set_vec2(int index, float x, float y) {
    auto& style = ed::GetStyle();
    switch (index) {
        case ed::StyleVar_SourceDirection: style.SourceDirection = ImVec2(x, y); break;
        case ed::StyleVar_TargetDirection: style.TargetDirection = ImVec2(x, y); break;
        case ed::StyleVar_PivotAlignment: style.PivotAlignment = ImVec2(x, y); break;
        case ed::StyleVar_PivotSize: style.PivotSize = ImVec2(x, y); break;
        case ed::StyleVar_PivotScale: style.PivotScale = ImVec2(x, y); break;
        case ed::StyleVar_GridSize: style.GridSize = ImVec2(x, y); break;
        default: break;
    }
}

void pne_style_set_vec4(int index, float x, float y, float z, float w) {
    auto& style = ed::GetStyle();
    switch (index) {
        case ed::StyleVar_NodePadding: style.NodePadding = ImVec4(x, y, z, w); break;
        default: break;
    }
}

void pne_style_set_angled_links(bool enabled) { ed::GetStyle().AngledLinks = enabled; }

} // extern "C"
