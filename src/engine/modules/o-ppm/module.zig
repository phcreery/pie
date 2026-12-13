const api = @import("../module_api.zig");
const std = @import("std");
const zigimg = @import("zigimg");
const slog = std.log.scoped(.@"o-ppm");

pub const def: api.ModuleDef = .{
    .desc = .{
        .name = "o-ppm",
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
    .createNodes = createNodes,
    .writeSink = writeSink,
};

pub fn initParams(pipe: api.PipelineHandle, mod: api.ModuleHandle) !void {
    try api.initParam(pipe, mod, "filename", @as([]const u8, "output.ppm"));
}

pub fn writeSink(allocator: std.mem.Allocator, io: std.Io, pipe: api.PipelineHandle, mod: api.ModuleHandle, mapped: *anyopaque) !void {
    const socket = try api.getModSocket(pipe, mod, "input");

    const filename = try api.getParam(pipe, mod, "filename", []const u8);
    slog.info("Filename param value: {s}", .{filename});

    const channels = try socket.resource.toGPUChannels();
    const download_buffer_ptr: [*]f16 = @ptrCast(@alignCast(mapped));
    const download_buffer_slice = download_buffer_ptr[0..(socket.roi.?.w * socket.roi.?.h * channels.count())];

    // EXPORT PPM
    {
        // convert f16 slice to f32 slice
        const output_slice = try allocator.alloc(f32, download_buffer_slice.len);
        defer allocator.free(output_slice);
        for (download_buffer_slice, 0..) |value, i| {
            output_slice[i] = @as(f32, value);
            // currently, value is in [0, 1] range, so we need to convert to [0, 255] range and clamp
            // const v = @as(f32, value) * 255.0;
            // output_slice[i] = if (v < 0.0) 0.0 else if (v > 255.0) 255.0 else v;
        }

        const byte_array2 = std.mem.sliceAsBytes(output_slice);

        var zig_image = try zigimg.Image.fromRawPixels(allocator, socket.roi.?.w, socket.roi.?.h, byte_array2[0..], .float32);
        defer zig_image.deinit(allocator);

        try zig_image.convert(allocator, .rgb24);

        var write_buffer2: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
        try zig_image.writeToFilePath(allocator, io, filename, write_buffer2[0..], .{ .ppm = .{} });
    }
}

pub fn createNodes(pipe: api.PipelineHandle, mod: api.ModuleHandle) !void {
    const node_desc: api.NodeDesc = comptime .{
        .type = .sink,
        .name = "sink",
        .sockets = &.{
            .{
                .name = "input",
                .access = .sink,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
            },
        },
    };
    const node = try api.addNode(pipe, mod, node_desc);
    try api.inheritSocket(pipe, mod, "input", node, "input");
}
