const std = @import("std");
const api = @import("modules/module_api.zig");
const Module = @import("Module.zig");
const pipeline = @import("pipeline.zig");
const std140 = @import("gpu").std140;
const slog = std.log.scoped(.param);

// =================
// Structured as Tagged Union for dynamic data
// =================

// unfortunately, I think all of these need to be runtime

const Self = @This();

desc: api.ParamDesc,
bytes: []u8, // we will store the value as bytes, and interpret it based on the type

/// Create a param from a descriptor, initializing it from the descriptor's
/// `default`. Missing defaults are zero.
pub fn fromDesc(allocator: std.mem.Allocator, desc: api.ParamDesc) !Self {
    const bytes = try allocator.alloc(u8, size_cpu(desc.len, desc.typ()));
    errdefer allocator.free(bytes);
    var self = Self{
        .desc = desc,
        .bytes = bytes,
    };
    try self.applyDescriptorDefault();
    return self;
}

pub fn init(allocator: std.mem.Allocator, desc: api.ParamDesc, initial: anytype) !Self {
    var self = try Self.fromDesc(allocator, desc);
    errdefer self.deinit(allocator);
    try self.set(initial);
    return self;
}

pub fn deinit(self: *Self, allocator: std.mem.Allocator) void {
    allocator.free(self.bytes);
}

/// Zero the storage, then write the descriptor's default value into it.
fn applyDescriptorDefault(self: *Self) !void {
    @memset(self.bytes, 0);

    switch (self.desc.type) {
        .i32 => |spec| if (spec.default) |values| try self.copyDefault(i32, .i32, values),
        .f32 => |spec| if (spec.default) |values| try self.copyDefault(f32, .f32, values),
        .enum_u32 => |spec| if (spec.default) |values| try self.copyDefault(u32, .enum_u32, values),
        .str => |spec| if (spec.default) |text| {
            if (text.len >= self.bytes.len) return error.InvalidParamDefault;
            @memcpy(self.bytes[0..text.len], text);
        },
    }
}

fn copyDefault(self: *Self, comptime T: type, typ: api.ParamType, values: []const T) !void {
    if (self.desc.typ() != typ) return error.InvalidParamDefault;
    if (values.len != self.desc.len) return error.InvalidParamDefault;
    const bytes = std.mem.sliceAsBytes(values);
    if (bytes.len != self.bytes.len) return error.InvalidParamDefault;
    @memcpy(self.bytes, bytes);
}

/// Restore the value from the module descriptor. Missing defaults are zero.
pub fn resetToDefault(self: *Self) bool {
    self.applyDescriptorDefault() catch return false;
    return true;
}

/// Whether the live value matches the descriptor default.
pub fn isDefault(self: Self) bool {
    return switch (self.desc.type) {
        .i32 => |spec| if (spec.default) |values| self.matchesDefault(i32, values) else self.isZero(),
        .f32 => |spec| if (spec.default) |values| self.matchesDefault(f32, values) else self.isZero(),
        .enum_u32 => |spec| if (spec.default) |values| self.matchesDefault(u32, values) else self.isZero(),
        .str => |spec| if (spec.default) |text| std.mem.eql(u8, self.get([]const u8), text) else self.isZero(),
    };
}

fn isZero(self: Self) bool {
    for (self.bytes) |byte| if (byte != 0) return false;
    return true;
}

fn matchesDefault(self: Self, comptime T: type, values: []const T) bool {
    if (values.len != self.desc.len) return false;
    return std.mem.eql(u8, self.bytes, std.mem.sliceAsBytes(values));
}

pub fn set(self: *Self, v: anytype) !void {
    const val_as_bytes = switch (@typeInfo(@TypeOf(v))) {
        // some checks for slices
        .pointer => |slice_info| blk: {
            if (slice_info.child != u8) {
                std.debug.print("Expected array of u8 for param {s}, but got array of {s}\n", .{
                    self.desc.name,
                    @typeName(slice_info.child),
                });
                return error.InvalidTypeForParamValue;
            }
            break :blk std.mem.sliceAsBytes(v);
        },
        else => std.mem.asBytes(&v),
    };
    // the value must fit the storage described by `desc`
    if (val_as_bytes.len > self.bytes.len) {
        std.debug.print("Value length {d} exceeds expected size {d} for param {s}\n", .{
            val_as_bytes.len,
            self.bytes.len,
            self.desc.name,
        });
        return error.InvalidLengthTypeForParamValue;
    }
    // zero the storage first so shorter writes (strings in particular) do
    // not leave a stale default or previous value behind
    @memset(self.bytes, 0);
    @memcpy(self.bytes[0..val_as_bytes.len], val_as_bytes);
}

pub fn get(self: Self, T: type) T {
    return switch (@typeInfo(T)) {
        .pointer => std.mem.sliceTo(std.mem.bytesAsSlice(u8, self.bytes), 0),
        else => std.mem.bytesToValue(T, self.bytes),
    };
}

pub const Value = union(api.ParamType) {
    i32: []align(1) const i32,
    f32: []align(1) const f32,
    str: []const u8,
    enum_u32: []align(1) const u32,
};

pub fn value(self: Self) Value {
    return switch (self.desc.typ()) {
        .i32 => .{ .i32 = std.mem.bytesAsSlice(i32, self.bytes[0 .. self.desc.len * @sizeOf(i32)]) },
        .f32 => .{ .f32 = std.mem.bytesAsSlice(f32, self.bytes[0 .. self.desc.len * @sizeOf(f32)]) },
        .str => .{ .str = std.mem.sliceTo(self.bytes, 0) },
        .enum_u32 => .{ .enum_u32 = std.mem.bytesAsSlice(u32, self.bytes[0 .. self.desc.len * @sizeOf(u32)]) },
    };
}

pub fn size_cpu(len: u32, typ: api.ParamType) usize {
    return switch (typ) {
        .i32 => @sizeOf(i32) * len,
        .f32 => @sizeOf(f32) * len,
        .str => @sizeOf(u8) * len,
        .enum_u32 => @sizeOf(u32) * len,
        // else => unreachable,
    };
}

// ================
// GPU related functions, which will be used to write the param data to a GPU buffer
// ================

pub fn size(self: Self) usize {
    return switch (self.desc.typ()) {
        .i32 => switch (self.desc.len) {
            1 => std140.size(i32),
            // 2 => std140.size([2]i32)
            else => unreachable,
        },
        .f32 => switch (self.desc.len) {
            1 => std140.size(f32),
            3 => std140.size([3]f32),
            4 => std140.size([4]f32),
            else => unreachable,
        },
        .enum_u32 => switch (self.desc.len) {
            1 => std140.size(u32),
            2 => std140.size([2]u32),
            3 => std140.size([3]u32),
            4 => std140.size([4]u32),
            else => unreachable,
        },
        else => unreachable,
    };
}

pub fn alignment(self: Self) usize {
    return switch (self.desc.typ()) {
        .i32 => switch (self.desc.len) {
            1 => std140.alignment(i32),
            else => unreachable,
        },
        .f32 => switch (self.desc.len) {
            1 => std140.alignment(f32),
            3 => std140.alignment([3]f32),
            4 => std140.alignment([4]f32),
            else => unreachable,
        },
        .enum_u32 => switch (self.desc.len) {
            1 => std140.alignment(u32),
            2 => std140.alignment([2]u32),
            3 => std140.alignment([3]u32),
            4 => std140.alignment([4]u32),
            else => unreachable,
        },
        else => unreachable,
    };
}

pub fn writeBytes(self: Self, buf: []u8) void {
    switch (self.desc.typ()) {
        .i32 => {
            @memcpy(buf[0..self.bytes.len], self.bytes);
        },
        .f32 => {
            @memcpy(buf[0..self.bytes.len], self.bytes);
        },
        .enum_u32 => {
            @memcpy(buf[0..self.bytes.len], self.bytes);
        },
        // writing strings to gpu are not supported
        else => unreachable,
    }
}

// similar to layoutStruct in std140.zig
pub fn layoutTaggedUnion(maybe_buf: ?[]u8, tu: []Self) !usize {
    var i: usize = 0;
    if (tu.len == 0) {
        return 0;
    }

    for (tu) |param| {
        const param_align = param.alignment();
        const param_size = param.size();

        // align i to param_align
        const align_offset = @mod(i, param_align);
        if (align_offset != 0) {
            i += param_align - align_offset;
        }

        if (maybe_buf) |buf| {
            param.writeBytes(buf[i..]);
        }

        i += param_size;
    }

    // round up i to alignment of largest param
    var struct_alignment: usize = 0;
    for (tu) |param| {
        const param_align = param.alignment();
        if (param_align > struct_alignment) {
            struct_alignment = param_align;
        }
    }
    const align_offset = @mod(i, struct_alignment);
    if (align_offset != 0) {
        i += struct_alignment - align_offset;
    }

    // return len
    return i;
}

test "layoutTaggedUnion" {
    const allocator = std.testing.allocator;
    var buf = try allocator.alloc(u8, 1024);
    defer allocator.free(buf);

    var tu = [_]Self{
        try Self.init(allocator, .{ .name = "a", .len = 1, .type = .{ .f32 = .{} } }, @as(f32, 3.14)),
        try Self.init(allocator, .{ .name = "b", .len = 1, .type = .{ .i32 = .{} } }, @as(i32, 42)),
        try Self.init(allocator, .{ .name = "c", .len = 1, .type = .{ .f32 = .{} } }, @as(f32, 2.718)),
    };
    defer for (&tu) |*param| param.deinit(allocator);

    const used_len = try layoutTaggedUnion(buf, tu[0..]);
    const bytes_buf = buf[0..used_len];

    std.debug.print("Used length: {d}\n", .{bytes_buf.len});
    // print bytes
    for (bytes_buf, 0..) |b, idx| {
        std.debug.print("{x:0>2} ", .{b});
        if ((idx + 1) % 4 == 0) {
            std.debug.print(" ", .{});
        }
        if ((idx + 1) % 16 == 0) {
            std.debug.print("\n", .{});
        }
    }
    std.debug.print("\n", .{});

    try std.testing.expectEqual(12, bytes_buf.len);

    const expect_f32_1: f32 = 3.14;
    try std.testing.expectEqualSlices(u8, std.mem.asBytes(&expect_f32_1)[0..4], bytes_buf[0..4]);

    const expect_i32: i32 = 42;
    try std.testing.expectEqualSlices(u8, std.mem.asBytes(&expect_i32)[0..4], bytes_buf[4..8]);

    const expect_f32_2: f32 = 2.718;
    try std.testing.expectEqualSlices(u8, std.mem.asBytes(&expect_f32_2)[0..4], bytes_buf[8..12]);
}

test "layoutTaggedUnion null arr" {
    const allocator = std.testing.allocator;
    var buf = try allocator.alloc(u8, 1024);
    defer allocator.free(buf);

    const tua = [4]?Self{
        try Self.init(allocator, .{ .name = "a", .len = 1, .type = .{ .f32 = .{} } }, @as(f32, 3.14)),
        try Self.init(allocator, .{ .name = "b", .len = 1, .type = .{ .i32 = .{} } }, @as(i32, 42)),
        try Self.init(allocator, .{ .name = "c", .len = 1, .type = .{ .f32 = .{} } }, @as(f32, 2.718)),
        null,
    };
    defer for (&tua) |*maybe_param_ptr| {
        var maybe_param = maybe_param_ptr.*;
        if (maybe_param) |*param| {
            param.deinit(allocator);
        }
    };

    var tu: [16]Self = undefined;
    var len: u32 = 0;
    for (tua, 0..) |maybe_p, i| {
        if (maybe_p) |p| {
            tu[i] = p;
            len = len + 1;
        }
    }

    const used_len = try layoutTaggedUnion(buf, tu[0..len]);
    const bytes_buf = buf[0..used_len];
    try std.testing.expectEqual(12, bytes_buf.len);
}

test "Param f32 get/set" {
    const allocator = std.testing.allocator;
    const Param = @This();
    var param = try Param.init(
        allocator,
        .{ .name = "test_param", .len = 1, .type = .{ .f32 = .{} } },
        @as(f32, 3.14),
    );
    defer param.deinit(allocator);

    const val = param.get(f32);
    try std.testing.expect(val == @as(f32, 3.14));

    try param.set(@as(f32, 2.718));
    const val2 = param.get(f32);
    try std.testing.expect(val2 == @as(f32, 2.718));
}

test "Param [2]f32 get/set" {
    const allocator = std.testing.allocator;
    const Param = @This();
    var param = try Param.init(
        allocator,
        .{ .name = "test_param", .len = 2, .type = .{ .f32 = .{} } },
        @as([2]f32, .{ 3.14, 2.718 }),
    );
    defer param.deinit(allocator);

    const val = param.get([2]f32);
    try std.testing.expectEqual(val, @as([2]f32, .{ 3.14, 2.718 }));

    try param.set(@as([2]f32, .{ 2.718, 1.618 }));
    const val2 = param.get([2]f32);
    try std.testing.expectEqual(val2, @as([2]f32, .{ 2.718, 1.618 }));

    try param.set(@as([2]f32, .{ 1.0, 2.0 }));
    const val3 = param.get([2]f32);
    try std.testing.expectEqual(val3, @as([2]f32, .{ 1.0, 2.0 }));
}

test "Param [2]enum_u32 get/set and std140 layout" {
    const allocator = std.testing.allocator;
    const Param = @This();
    var param = try Param.init(
        allocator,
        .{
            .name = "mask",
            .len = 2,
            .type = .{ .enum_u32 = .{ .names = &.{ "none", "a", "b" } } },
        },
        @as([2]u32, .{ 2, 5 }),
    );
    defer param.deinit(allocator);

    try std.testing.expectEqual(@as([2]u32, .{ 2, 5 }), param.get([2]u32));
    const values = param.value().enum_u32;
    try std.testing.expectEqual(@as(usize, 2), values.len);
    try std.testing.expectEqual(@as(u32, 2), values[0]);
    try std.testing.expectEqual(@as(u32, 5), values[1]);

    // both values must be addressable and laid out as vec2<u32>
    try std.testing.expectEqual(@as(usize, 8), param.size());
    try std.testing.expectEqual(@as(usize, 8), param.alignment());
    var gpu_bytes: [8]u8 = undefined;
    param.writeBytes(&gpu_bytes);
    try std.testing.expectEqualSlices(u8, std.mem.asBytes(&[_]u32{ 2, 5 }), &gpu_bytes);
}

test "Param module init string" {
    const allocator = std.testing.allocator;
    const Param = @This();
    var param = try Param.init(
        allocator,
        .{ .name = "test_param", .len = 256, .type = .{ .str = .{} } },
        @as([]const u8, "asdf"),
    );
    defer param.deinit(allocator);

    const val = param.get([]const u8);
    try std.testing.expectEqualStrings(@as([]const u8, "asdf"), val);

    try param.set(@as([]const u8, "qwer"));

    const val2 = param.get([]const u8);
    try std.testing.expectEqualStrings(@as([]const u8, "qwer"), val2);
}
