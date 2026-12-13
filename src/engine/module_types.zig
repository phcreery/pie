const std = @import("std");
const gpu = @import("gpu");
const ui = @import("ui.zig");

const ColorProfile = @import("ColorProfile.zig");
pub const ImgParams = @import("ImgParams.zig");
pub const ImgParamsGpu = ImgParams.ImgParamsGpu;

/// The type of data stored in a buffer or texture element. Sockets may declare
/// `.any` and take the concrete type from the connection.
pub const DataType = enum {
    u8,
    u16,
    u32,
    i32,
    f16,
    f32,
    any,

    /// Bytes per scalar element.
    pub fn elementSize(self: DataType) u32 {
        return switch (self) {
            .u8 => 1,
            .u16, .f16 => 2,
            .u32, .i32, .f32 => 4,
            .any => 1,
        };
    }

    /// The GPU-side scalar type. Only a resolved socket can produce one.
    pub fn toGPU(self: DataType) error{UnresolvedDatatype}!gpu.DataType {
        return switch (self) {
            .u8 => .u8,
            .u16 => .u16,
            .u32 => .u32,
            .i32 => .i32,
            .f16 => .f16,
            .f32 => .f32,
            .any => error.UnresolvedDatatype,
        };
    }
};

/// What a socket carries: a texture with a channel layout, a storage buffer, or
/// a wildcard resolved from the connection. Only the texture case has a GPU
/// representation; the pipeline switches on the tag before allocating.
pub const Resource = union(enum) {
    texture: gpu.Channels,
    buffer,
    any,

    /// GPU channel layout for a texture socket.
    pub fn toGPUChannels(self: Resource) error{NoTextureRepresentation}!gpu.Channels {
        return switch (self) {
            .texture => |channels| channels,
            .buffer, .any => error.NoTextureRepresentation,
        };
    }

    /// Channel layout for textures, the tag name for buffers/wildcards.
    pub fn name(self: Resource) []const u8 {
        return switch (self) {
            .texture => |channels| @tagName(channels),
            .buffer, .any => @tagName(self),
        };
    }

    /// Tag-and-payload equality; `==` is not defined for unions.
    pub fn eql(a: Resource, b: Resource) bool {
        if (std.meta.activeTag(a) != std.meta.activeTag(b)) return false;
        return switch (a) {
            .texture => |channels| channels == b.texture,
            .buffer, .any => true,
        };
    }
};

/// How a parameter's value bytes are encoded.
pub const ParamType = enum {
    i32,
    f32,
    str,
    enum_u32,
};

/// Initial/reset value for a parameter, tagged like `ParamType`.
pub const ParamDefault = union(ParamType) {
    i32: []const i32,
    f32: []const f32,
    str: []const u8,
    enum_u32: []const u32,
};

/// A module parameter: its name, element count and element type. Part of the
/// module API — `ModuleDesc.params` is an array of these.
pub const ParamDesc = struct {
    name: []const u8,
    len: u32,
    typ: ParamType,
    /// Names of the `enum_u32` values, in value order.
    enum_names: []const []const u8 = &.{},
    /// Value written at creation and restored by Reset. Omitted means zero.
    default: ?ParamDefault = null,
};

pub const ShaderTypeEnum = enum {
    file,
    string,
};

const ShaderSource = union(ShaderTypeEnum) {
    /// path string
    file: []const u8,
    /// inline string or use `@embedFile`
    string: []const u8,
};

// uhh, this is duplicate....
pub const ShaderLanguage = enum {
    wgsl,
    spirv,
    glsl,
};

// uhh, this is duplicate....
pub const ShaderLanguageSource = union(ShaderLanguage) {
    wgsl: ShaderSource,
    spirv: []const u8,
    glsl: ShaderSource,
};

// uhh, this is duplicate....
pub const SocketType = enum {
    read,
    write,
    source,
    sink,
};

pub const SocketDesc = struct {
    name: []const u8,
    access: SocketType,
    resource: Resource,
    datatype: DataType,
    color_profile: ?ColorProfile = null,
};

pub const MAX_SOCKETS = 8;
pub const Sockets = [MAX_SOCKETS]?SocketDesc;

pub const NodeType = enum {
    compute,
    source,
    sink,
};

pub const NodeDesc = struct {
    type: NodeType, // TODO: infer from sockets
    shader: ?ShaderLanguageSource = null,
    name: []const u8,
    sockets: []const SocketDesc,
};

pub const ModuleType = enum {
    compute,
    source,
    sink,
};

pub const ModuleDesc = struct {
    name: []const u8,
    type: ModuleType,
    params: []const ParamDesc,

    /// UI hints for the editor; index-aligned with `params`.
    params_ui: []const ui.ParamUI,

    // The sockets describe the module's input and output interface
    sockets: []const SocketDesc,
};
