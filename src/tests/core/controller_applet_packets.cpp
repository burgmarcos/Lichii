// SPDX-FileCopyrightText: Copyright 2026 Lichii contributors
// SPDX-License-Identifier: GPL-3.0-or-later

#include <algorithm>
#include <cstring>

#include <catch2/catch_test_macros.hpp>

#include "common/scope_exit.h"
#include "core/core.h"
#include "core/core_timing.h"
#include "core/frontend/applets/controller.h"
#include "core/hle/kernel/k_thread.h"
#include "core/hle/kernel/kernel.h"
#include "core/hle/service/am/applet.h"
#include "core/hle/service/am/applet_data_broker.h"
#include "core/hle/service/am/frontend/applet_controller.h"
#include "tests/core/system_test_context.h"

namespace {

class RecordingControllerApplet final : public Core::Frontend::ControllerApplet {
public:
    void Close() const override {}
    void ReconfigureControllers(ReconfigureCallback callback,
                                const Core::Frontend::ControllerParameters&) const override {
        ++calls;
        callback(true);
    }

    mutable int calls{};
};

} // namespace

TEST_CASE("Controller applet validates packet sizes before executing", "[core][am][applets]") {
    using namespace Service::AM;
    using namespace Service::AM::Frontend;
    using Mode = ControllerSupportMode;

    ScopedSystemTestContext environment;
    Core::System system;
    REQUIRE(system.Initialize());
    auto& kernel = system.Kernel();
    Kernel::KThread bootstrap{kernel};
    REQUIRE(Kernel::KThread::InitializeDummyThread(system, &bootstrap, nullptr).IsSuccess());
    kernel.SetCurrentEmuThread(&bootstrap);
    kernel.Initialize();
    SCOPE_EXIT {
        system.CoreTiming().ClearPendingEvents();
        kernel.Shutdown();
        kernel.SetCurrentEmuThread(nullptr);
        kernel.UnregisterKernelObject(&bootstrap);
    };

    const auto check = [&](u32 version, Mode mode, int packet, int adjustment, bool valid) {
        CAPTURE(version, static_cast<int>(mode), packet, adjustment);
        auto applet = std::make_shared<Applet>(system, std::make_unique<Service::Process>(system),
                                               false);
        applet->caller_applet_broker = std::make_shared<AppletDataBroker>(system);
        auto& broker = *applet->caller_applet_broker;
        RecordingControllerApplet frontend;
        Controller controller{system, applet, LibraryAppletMode::NoUi, frontend};

        const auto push = [&](const auto& args, int index) {
            if (packet >= 0 && index >= packet && adjustment == 0) {
                return;
            }
            const auto size = static_cast<size_t>(static_cast<int>(sizeof(args)) +
                                                  (packet == index ? adjustment : 0));
            std::vector<u8> bytes(size);
            std::memcpy(bytes.data(), &args, (std::min)(size, sizeof(args)));
            broker.GetInData().Push(kernel, std::make_shared<IStorage>(system, std::move(bytes)));
        };

        CommonArguments common{};
        common.library_version = version;
        ControllerSupportArgPrivate private_arg{};
        private_arg.arg_private_size = sizeof(private_arg);
        private_arg.mode = mode;
        push(common, 0);
        push(private_arg, 1);
        if (mode == Mode::ShowControllerFirmwareUpdate) {
            push(ControllerUpdateFirmwareArg{}, 2);
        } else if (mode == Mode::ShowControllerKeyRemappingForSystem) {
            push(ControllerKeyRemappingArg{}, 2);
        } else if (version == 5) {
            push(ControllerSupportArgOld{}, 2);
        } else {
            push(ControllerSupportArgNew{}, 2);
        }

        controller.Initialize();
        CHECK(controller.IsInitialized() == valid);
        if (!valid || mode == Mode::ShowControllerSupport) {
            controller.Execute();
            CHECK(frontend.calls == (valid ? 1 : 0));
            CHECK(applet->is_completed);
            std::shared_ptr<IStorage> storage;
            REQUIRE(broker.GetOutData().Pop(kernel, &storage).IsSuccess());
            const auto bytes = storage->GetData();
            REQUIRE(bytes.size() == sizeof(ControllerSupportResultInfo));
            ControllerSupportResultInfo result{};
            std::memcpy(&result, bytes.data(), sizeof(result));
            CHECK(result.result ==
                  (valid ? ControllerSupportResult::Success : ControllerSupportResult::Cancel));
        }
    };

    check(8, Mode::ShowControllerSupport, 0, 1, true);
    check(10, Mode::ShowControllerSupport, 2, 1, true);
    check(10, Mode::ShowControllerSupport, 2, -1, false);
    for (int adjustment : {-1, 0, 1}) {
        check(8, Mode::ShowControllerSupport, 1, adjustment, false);
        check(5, Mode::ShowControllerSupport, 2, adjustment, false);
        check(8, Mode::ShowControllerSupport, 2, adjustment, false);
        check(8, Mode::ShowControllerFirmwareUpdate, 2, adjustment, false);
        check(8, Mode::ShowControllerKeyRemappingForSystem, 2, adjustment, false);
    }
    check(8, Mode::ShowControllerSupport, 0, -1, false);
    check(8, Mode::ShowControllerSupport, 0, 0, false);
    check(5, Mode::ShowControllerSupport, -1, 0, true);
    check(9, Mode::ShowControllerSupport, -1, 0, true);
    check(8, Mode::ShowControllerFirmwareUpdate, -1, 0, true);
    check(8, Mode::ShowControllerKeyRemappingForSystem, -1, 0, true);
}
