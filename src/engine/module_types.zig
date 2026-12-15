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

pub const ParamType = enum {
    i32,
    f32,
    str,
    enum_u32,
};

pub const ParamTypeSpec = union(ParamType) {
    i32: IntSpec,
    f32: FloatSpec,
    str: StringSpec,
    enum_u32: EnumSpec,

    pub const IntSpec = struct {
        default: ?[]const i32 = null,
    };
    pub const FloatSpec = struct {
        default: ?[]const f32 = null,
    };
    pub const EnumSpec = struct {
        /// Names of the `enum_u32` values, in value order.
        names: []const []const u8 = &.{},
        default: ?[]const u32 = null,
    };
    pub const StringSpec = struct {
        default: ?[]const u8 = null,
    };
};

pub const ParamDesc = struct {
    name: []const u8,
    len: u32,
    type: ParamTypeSpec,

    pub fn typ(self: ParamDesc) ParamType {
        return std.meta.activeTag(self.type);
    }

    pub fn enumNames(self: ParamDesc) []const []const u8 {
        return switch (self.type) {
            .enum_u32 => |spec| spec.names,
            else => &.{},
        };
    }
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
