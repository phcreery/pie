const api = @import("../module_api.zig");

pub const def: api.ModuleDef = .{
    .desc = @import("module.zon"),
    .createNodes = createNodes,
};

pub fn createNodes(pipe: api.PipelineHandle, mod: api.ModuleHandle) !void {
    const mod_output_sock = try api.getModSocket(pipe, mod, "output");
    const node_filmcurv = try api.addNode(pipe, mod, @import("node.filmcurv.zon"));
    try api.setNodeRunSize(pipe, node_filmcurv, mod_output_sock.roi.?);
    try api.inheritSocket(pipe, mod, "input", node_filmcurv, "input");
    try api.inheritSocket(pipe, mod, "output", node_filmcurv, "output");
}
