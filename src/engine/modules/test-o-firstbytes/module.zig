const api = @import("../module_api.zig");
const std = @import("std");

pub const def: api.ModuleDef = .{
    .desc = .{
        .name = "test-o-2468",
        .type = .sink,
        .params = &.{},
        .params_ui = &.{},
        .sockets = &.{
            .{
                .name = "input",
                .access = .sink,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
            },
        },
    },
    .writeSink = writeSink,
    .createNodes = createNodes,
};

pub fn writeSink(allocator: std.mem.Allocator, io: std.Io, pipe: api.PipelineHandle, mod: api.ModuleHandle, mapped: *anyopaque) !void {
    _ = allocator;
    _ = io;
    const sock = try api.getModSocket(pipe, mod, "input");
    const channels = try sock.resource.toGPUChannels();
    const download_buffer_ptr: [*]f16 = @ptrCast(@alignCast(mapped));
    const download_buffer_slice = download_buffer_ptr[0..(sock.roi.?.w * sock.roi.?.h * channels.count())];
    std.debug.print("Downloaded buffer [0..4]: {any}\n", .{download_buffer_slice[0..4]});
}

pub fn createNodes(pipe: api.PipelineHandle, mod: api.ModuleHandle) !void {
    const node = try api.addNode(pipe, mod, .{
        .type = .sink,
        .name = "Sink",
        .sockets = &.{
            try api.copyModSocket(def.desc, "input"),
        },
    });
    try api.inheritSocket(pipe, mod, "input", node, "input");
}
