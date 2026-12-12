//! GPU-side vocabulary: texture channel layouts and scalar element types.

pub const ROI = @import("ROI.zig");
pub const std140 = @import("std140.zig");

/// Texture channel layout.
///
/// `.rggb` is a *semantic* single-channel texture: the data is RGGB bayer
/// mosaic, but it is stored one photosite per texel on the GPU. Shaders decode
/// the bayer phase from coords; WGSL declares the underlying storage type.
pub const Channels = enum {
    r,
    rgba,
    rggb,

    /// Number of channels stored per element.
    pub fn count(self: Channels) u32 {
        return switch (self) {
            .rgba => 4,
            .r, .rggb => 1,
        };
    }
};

/// The scalar element type. For textures this is the channel type. For
/// buffers this is the type of one array element.
pub const DataType = enum {
    u8,
    u16,
    u32,
    i32,
    f16,
    f32,

    /// Bytes per scalar element.
    pub fn elementSize(self: DataType) u32 {
        return switch (self) {
            .u8 => 1,
            .u16, .f16 => 2,
            .u32, .i32, .f32 => 4,
        };
    }
};

test {
    _ = ROI;
    _ = Channels;
    _ = DataType;
    _ = std140;
}
