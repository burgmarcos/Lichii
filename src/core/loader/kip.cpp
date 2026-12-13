// SPDX-FileCopyrightText: Copyright 2026 Eden Emulator Project
// SPDX-License-Identifier: GPL-3.0-or-later

// SPDX-License-Identifier: GPL-2.0-or-later

#include <array>
#include <cstring>
#include <limits>

#include "common/random.h"
#include "common/settings.h"
#include "core/core.h"
#include "core/file_sys/kernel_executable.h"
#include "core/file_sys/program_metadata.h"
#include "core/hle/kernel/code_set.h"
#include "core/hle/kernel/k_memory_manager.h"
#include "core/hle/kernel/k_process.h"
#include "core/hle/kernel/kernel.h"
#include "core/loader/kip.h"
#include "core/memory.h"

namespace Loader {

namespace {
constexpr u64 PageAlignSize(u64 size) {
    return (size + Core::Memory::LICHII_PAGEMASK) & ~Core::Memory::LICHII_PAGEMASK;
}
} // Anonymous namespace

AppLoader_KIP::AppLoader_KIP(FileSys::VirtualFile file_)
    : AppLoader(std::move(file_)), kip(std::make_unique<FileSys::KIP>(file)) {}

AppLoader_KIP::~AppLoader_KIP() = default;

FileType AppLoader_KIP::IdentifyType(const FileSys::VirtualFile& in_file) {
    u32_le magic{};
    if (in_file->GetSize() < sizeof(u32) || in_file->ReadObject(&magic) != sizeof(u32)) {
        return FileType::Error;
    }

    if (magic == Common::MakeMagic('K', 'I', 'P', '1')) {
        return FileType::KIP;
    }

    return FileType::Error;
}

FileType AppLoader_KIP::GetFileType() const {
    return (kip != nullptr && kip->GetStatus() == ResultStatus::Success) ? FileType::KIP
                                                                         : FileType::Error;
}

AppLoader::LoadResult AppLoader_KIP::Load(Kernel::KProcess& process, Core::System& system) {
    if (is_loaded) {
        return {ResultStatus::ErrorAlreadyLoaded, {}};
    }

    if (kip == nullptr) {
        return {ResultStatus::ErrorNullFile, {}};
    }

    if (kip->GetStatus() != ResultStatus::Success) {
        return {kip->GetStatus(), {}};
    }

    const auto get_kip_address_space_type = [](const auto& kip_type) {
        return kip_type.Is64Bit()
                   ? (kip_type.Is39BitAddressSpace() ? FileSys::ProgramAddressSpaceType::Is39Bit
                                                     : FileSys::ProgramAddressSpaceType::Is36Bit)
                   : FileSys::ProgramAddressSpaceType::Is32Bit;
    };

    const auto address_space = get_kip_address_space_type(*kip);

    FileSys::ProgramMetadata metadata;
    metadata.LoadManual(kip->Is64Bit(), address_space, kip->GetMainThreadPriority(),
                        kip->GetMainThreadCpuCore(), kip->GetMainThreadStackSize(),
                        kip->GetTitleID(), 0xFFFFFFFFFFFFFFFF, 0x1FE00000,
                        kip->GetKernelCapabilities());

    Kernel::CodeSet codeset;
    const u64 bss_offset = PageAlignSize(kip->GetBSSOffset());
    const u64 bss_size = PageAlignSize(kip->GetBSSSize());
    const u64 image_size = bss_offset + bss_size;
    if (image_size == 0 || image_size > std::numeric_limits<u32>::max() ||
        image_size > codeset.memory.max_size()) {
        return {ResultStatus::ErrorBadKIPHeader, {}};
    }

    const std::array sections{kip->GetTextSection(), kip->GetRODataSection(), kip->GetDataSection()};
    const std::array offsets{kip->GetTextOffset(), kip->GetRODataOffset(), kip->GetDataOffset()};
    // Validate both the copied bytes and the page ranges used by LoadModule.
    for (std::size_t i = 0; i < sections.size(); ++i) {
        if (sections[i].empty()) {
            continue;
        }
        const u32 offset = offsets[i];
        if ((offset & Core::Memory::LICHII_PAGEMASK) != 0 || offset > bss_offset ||
            sections[i].size() > bss_offset - offset) {
            return {ResultStatus::ErrorBadKIPHeader, {}};
        }
        codeset.segments[i] = {offset, offset, static_cast<u32>(PageAlignSize(sections[i].size()))};
    }

    // LoadModule applies one writable range to both .data and .bss.
    if (bss_size != 0) {
        auto& data = codeset.DataSegment();
        if (data.size == 0) {
            data.offset = static_cast<std::size_t>(bss_offset);
            data.addr = bss_offset;
        } else if (data.offset + u64{data.size} != bss_offset) {
            return {ResultStatus::ErrorBadKIPHeader, {}};
        }
        data.size += static_cast<u32>(bss_size);
    }

    const auto default_metadata = FileSys::ProgramMetadata::GetDefault();
    const auto pool = static_cast<Kernel::KMemoryManager::Pool>(default_metadata.GetPoolPartition());
    if (image_size > system.Kernel().MemoryManager().GetSize(pool)) {
        return {ResultStatus::ErrorBadKIPHeader, {}};
    }

    codeset.memory.resize(static_cast<std::size_t>(image_size));
    for (std::size_t i = 0; i < sections.size(); ++i) {
        if (!sections[i].empty()) {
            std::memcpy(codeset.memory.data() + codeset.segments[i].offset, sections[i].data(),
                        sections[i].size());
        }
    }

    // TODO: this is bad form of ASLR, it sucks
    std::uintptr_t aslr_offset = ((::Settings::values.rng_seed_enabled.GetValue()
        ? ::Settings::values.rng_seed.GetValue() : Common::Random::Random64(0)) << 12) & 0xfff000;

    // Setup the process code layout
    if (process.LoadFromMetadata(system.Kernel(), default_metadata, codeset.memory.size(), 0,
                                 aslr_offset).IsError()) {
        return {ResultStatus::ErrorNotInitialized, {}};
    }
    const VAddr base_address = GetInteger(process.GetEntryPoint());
    process.LoadModule(system.Kernel(), std::move(codeset), base_address);

    LOG_DEBUG(Loader, "loaded module {} @ {:#x}", kip->GetName(), base_address);

    is_loaded = true;
    return {ResultStatus::Success,
            LoadParameters{kip->GetMainThreadPriority(), kip->GetMainThreadStackSize()}};
}

} // namespace Loader
