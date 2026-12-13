const api = @import("../module_api.zig");
const std = @import("std");
const zigimg = @import("zigimg");
const slog = std.log.scoped(.@"o-png");

pub const def: api.ModuleDef = .{
    .desc = .{
        .name = "o-png",
        .type = .sink,
        .params_ui = &.{},
        .params = &.{
            .{ .name = "filename", .len = 256, .typ = .str },
        },
        .sockets = &.{
            .{
                .name = "input",
                .access = .sink,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
                .color_profile = .any,
            },
        },
    },
    .initParams = initParams,
    .writeSink = writeSink,
    .createNodes = createNodes,
};

pub fn initParams(pipe: api.PipelineHandle, mod: api.ModuleHandle) !void {
    try api.initParam(pipe, mod, "filename", @as([]const u8, "output.png"));
}

pub fn writeSink(allocator: std.mem.Allocator, io: std.Io, pipe: api.PipelineHandle, mod: api.ModuleHandle, mapped: *anyopaque) !void {
    const sock = try api.getModSocket(pipe, mod, "input");
    const channels = try sock.resource.toGPUChannels();
    const download_buffer_ptr: [*]f16 = @ptrCast(@alignCast(mapped));
    const download_buffer_slice = download_buffer_ptr[0..(sock.roi.?.w * sock.roi.?.h * channels.count())];

    // EXPORT PNG
    {
        // convert f16 slice to f32 slice
        slog.info("Casting f16 to f32", .{});
        const output_slice = try allocator.alloc(f32, download_buffer_slice.len);
        defer allocator.free(output_slice);
        for (download_buffer_slice, 0..) |value, i| {
            output_slice[i] = @as(f32, value);
        }
        slog.info("Casting to bytes", .{});
        const byte_array2 = std.mem.sliceAsBytes(output_slice);

        slog.info("Giving to zigimg", .{});
        var zig_image = try zigimg.Image.fromRawPixels(allocator, sock.roi.?.w, sock.roi.?.h, byte_array2[0..], .float32);
        defer zig_image.deinit(allocator);

        slog.info("Converting to RGBA64", .{});
        try zig_image.convert(allocator, .rgba64);

        const filename = try api.getParam(pipe, mod, "filename", []const u8);
        slog.info("Writing PNG to file {s}", .{filename});
        var write_buffer2: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
        try zig_image.writeToFilePath(allocator, io, filename, write_buffer2[0..], .{ .png = .{} });
    }
}

pub fn createNodes(pipe: api.PipelineHandle, mod: api.ModuleHandle) !void {
    const node_desc: api.NodeDesc = comptime .{
        .type = .sink,
        .name = "sink",
        .sockets = &.{
            try api.copyModSocket(def.desc, "input"),
        },
    };
    const node = try api.addNode(pipe, mod, node_desc);
    try api.inheritSocket(pipe, mod, "input", node, "input");
}
