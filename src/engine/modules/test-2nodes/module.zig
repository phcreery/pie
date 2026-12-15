const api = @import("../module_api.zig");

pub const def: api.ModuleDef = .{
    .desc = .{
        .name = "test-2nodes",
        .type = .compute,
        .params_ui = &.{},
        .params = &.{
            .{ .name = "value", .len = 1, .type = .{ .i32 = .{ .default = &.{1} } } },
        },
        .sockets = &.{
            .{
                .name = "input",
                .access = .read,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
            },
            .{
                .name = "output",
                .access = .write,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
            },
        },
    },
    .init = null,
    .deinit = null,
    .readSource = null,
    .writeSink = null,
    .createNodes = createNodes,
    .modifyOut = null,
};

pub fn createNodes(pipe: api.PipelineHandle, mod: api.ModuleHandle) !void {
    const mod_output_sock = try api.getModSocket(pipe, mod, "output");
    const node_add_desc: api.NodeDesc = comptime .{
        .type = .compute,
        .shader = .{ .wgsl = .{ .string = @embedFile("./add.wgsl") } },
        .name = "add",
        .sockets = &.{
            .{
                .name = "input",
                .access = .read,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
            },
            .{
                .name = "output",
                .access = .write,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
            },
        },
    };
    const node_add = try api.addNode(pipe, mod, node_add_desc);
    try api.setNodeSocketRoi(pipe, node_add, "output", mod_output_sock.roi);
    try api.setNodeRunSize(pipe, node_add, mod_output_sock.roi);
    const node_sub_desc: api.NodeDesc = comptime .{
        .type = .compute,
        .shader = .{ .wgsl = .{ .string = @embedFile("sub.wgsl") } },
        .name = "sub",
        .sockets = &.{
            .{
                .name = "input",
                .access = .read,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
            },
            .{
                .name = "output",
                .access = .write,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
            },
        },
    };
    const node_sub = try api.addNode(pipe, mod, node_sub_desc);
    try api.setNodeSocketRoi(pipe, node_sub, "input", mod_output_sock.roi);
    try api.setNodeRunSize(pipe, node_sub, mod_output_sock.roi);

    try api.inheritSocket(pipe, mod, "input", node_add, "input");
    try api.connectNodesByName(pipe, node_add, "output", node_sub, "input");
    try api.inheritSocket(pipe, mod, "output", node_sub, "output");
}
