// SPDX-FileCopyrightText: Copyright 2025 Eden Emulator Project
// SPDX-License-Identifier: GPL-3.0-or-later

// SPDX-License-Identifier: GPL-2.0-or-later

#include <limits>

#include "common/algorithm.h"
#include "video_core/engines/engine_upload.h"
#include "video_core/guest_memory.h"
#include "video_core/memory_manager.h"
#include "video_core/rasterizer_interface.h"
#include "video_core/textures/decoders.h"

namespace Tegra::Engines::Upload {

namespace {

/// The power of two bytes a swizzled upload moves per element.
u32 SwizzleBppShift(const Registers& regs) {
    return Common::FoldRight(
        4U, [](u32 x, u32 y) { return (std::min)(x, static_cast<u32>(std::countr_zero(y))); },
        regs.dest.width, regs.line_length_in, regs.dest.x, static_cast<u32>(regs.dest.Address()));
}

} // Anonymous namespace

WrittenRange UploadedRange(const Registers& regs, bool is_linear) {
    const GPUVAddr address = regs.dest.Address();
    if (is_linear) {
        if (regs.line_count == 0 || regs.line_length_in == 0) {
            return {};
        }
        // The last line ends last, whatever the pitch.
        return {address, u64{regs.dest.pitch} * (regs.line_count - 1) + regs.line_length_in};
    }
    const u32 bpp_shift = SwizzleBppShift(regs);
    return {address, Tegra::Texture::CalculateSize(
                         true, 1U << bpp_shift, regs.dest.width >> bpp_shift, regs.dest.height,
                         regs.dest.depth, regs.dest.BlockHeight(), regs.dest.BlockDepth())};
}

State::State(MemoryManager& memory_manager_, Registers& regs_)
    : regs{regs_}, memory_manager{memory_manager_} {}

State::~State() = default;

void State::BindRasterizer(VideoCore::RasterizerInterface* rasterizer_) {
    rasterizer = rasterizer_;
}

void State::ProcessExec(const bool is_linear_) {
    write_offset = 0;
    pending_data.clear();
    line_length = regs.line_length_in;
    line_count = regs.line_count;
    const u64 size = u64{line_length} * line_count;
    copy_size = size <= std::numeric_limits<u32>::max() ? static_cast<u32>(size) : 0;
    is_linear = is_linear_;
}

void State::ProcessData(const u32 data, const bool is_last_call) {
    ProcessData({reinterpret_cast<const u8*>(&data), sizeof(data)}, is_last_call);
}

void State::ProcessData(const u32* data, size_t num_data) {
    if (num_data == 0 || num_data > std::numeric_limits<size_t>::max() / sizeof(u32)) {
        return;
    }
    ProcessData({reinterpret_cast<const u8*>(data), num_data * sizeof(u32)}, true);
}

void State::ProcessData(std::span<const u8> data, bool is_last_call) {
    if (copy_size == 0) {
        return;
    }
    // The split GPU thread tracks writes using the live registers. Do not transfer data
    // if the source geometry no longer matches the exec that started it.
    if (regs.line_length_in != line_length || regs.line_count != line_count) {
        pending_data.clear();
        copy_size = 0;
        return;
    }

    const bool partial = CanFastLinearBatch();
    data = data.first((std::min<size_t>)(data.size(), copy_size - write_offset));
    write_offset += static_cast<u32>(data.size());
    const bool ready = is_last_call && (partial || write_offset == copy_size);
    // A complete batch can be written directly. Stage only bytes that must wait.
    if (!ready || !pending_data.empty()) {
        if (!data.empty()) {
            pending_data.insert(pending_data.end(), data.begin(), data.end());
        }
        if (!ready) {
            return;
        }
        data = pending_data;
    }
    if (!data.empty()) {
        if (partial) {
            const GPUVAddr address = regs.dest.Address() + (write_offset - data.size());
            rasterizer->AccelerateInlineToMemory(address, data.size(), data);
        } else {
            WriteData(data);
        }
    }
    pending_data.clear();
}

void State::WriteData(std::span<const u8> read_buffer) {
    if (read_buffer.size() < copy_size) {
        return;
    }
    const GPUVAddr address{regs.dest.Address()};
    if (is_linear) {
        for (size_t line = 0; line < line_count; ++line) {
            const GPUVAddr dest_line = address + u64{line} * regs.dest.pitch;
            const auto row = read_buffer.subspan(line * line_length, line_length);
            rasterizer->AccelerateInlineToMemory(dest_line, row.size(), row);
        }
    } else {
        // As UploadedRange places it.
        const u32 bpp_shift = SwizzleBppShift(regs);
        const u32 width = regs.dest.width >> bpp_shift;
        const u32 x_elements = line_length >> bpp_shift;
        const u32 x_offset = regs.dest.x >> bpp_shift;
        const u32 bytes_per_pixel = 1U << bpp_shift;
        if (x_offset > width || x_elements > width - x_offset ||
            regs.dest.y >= regs.dest.height || regs.dest.depth == 0) {
            return;
        }
        // SwizzleSubrect strides the source by a full surface height between slices.
        const u32 rows_per_slice = regs.dest.height - regs.dest.y;
        const u32 last_slice = (std::min)((line_count - 1) / rows_per_slice, regs.dest.depth - 1);
        const u32 last_rows = (std::min)(line_count - last_slice * rows_per_slice, rows_per_slice);
        if (u64{last_slice} * regs.dest.height + last_rows > read_buffer.size() / line_length) {
            return;
        }
        const std::size_t dst_size = Tegra::Texture::CalculateSize(
            true, bytes_per_pixel, width, regs.dest.height, regs.dest.depth,
            regs.dest.BlockHeight(), regs.dest.BlockDepth());

        Tegra::Memory::GpuGuestMemoryScoped<u8,
                                            Tegra::Memory::GuestMemoryFlags::SafeReadCachedWrite>
            tmp(memory_manager, address, dst_size, &tmp_buffer);

        Tegra::Texture::SwizzleSubrect(tmp, read_buffer, bytes_per_pixel, width, regs.dest.height,
                                       regs.dest.depth, x_offset, regs.dest.y, x_elements,
                                       line_count, regs.dest.BlockHeight(),
                                       regs.dest.BlockDepth(), line_length,
                                       memory_manager.UsesNativeTiling());
    }
}

} // namespace Tegra::Engines::Upload
