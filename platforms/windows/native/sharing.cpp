#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <atomic>
#include <shobjidl_core.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.ApplicationModel.DataTransfer.h>

#include "runtime/integration.h"

using namespace winrt;
using namespace Windows::ApplicationModel::DataTransfer;

// A target choice says nothing about delivery. Windows has no reliable
// dismissal event. Ignore callbacks from superseded presentations.
static DataTransferManager manager{nullptr};
static event_token token{}, selection{};
static std::atomic_uint generation{0}, selected{0};

extern "C" void moi_share_close(void) {
    ++generation;
    if (manager) {
        if (token.value) manager.DataRequested(token);
        if (selection.value) manager.TargetApplicationChosen(selection);
        token = selection = {};
        manager = nullptr;
    }
}
extern "C" int moi_native_share(SDL_Window *primary, const char *title, const char *body) {
    HWND window = static_cast<HWND>(SDL_GetPointerProperty(SDL_GetWindowProperties(primary),
        SDL_PROP_WINDOW_WIN32_HWND_POINTER, nullptr));
    if (!window) return 0;
    try {
        moi_share_close();
        const auto current = generation.load();
        auto factory = get_activation_factory<DataTransferManager, IDataTransferManagerInterop>();
        check_hresult(factory->GetForWindow(window, guid_of<DataTransferManager>(), put_abi(manager)));
        token = manager.DataRequested([current, subject = to_hstring(title), content = to_hstring(body)]
            (DataTransferManager const&, DataRequestedEventArgs const& args) {
                if (generation.load() != current) return;
                auto data = args.Request().Data();
                data.Properties().Title(subject);
                data.SetText(content);
            });
        selection = manager.TargetApplicationChosen([current](DataTransferManager const&,
                TargetApplicationChosenEventArgs const&) {
            if (generation.load() == current && selected.exchange(current) != current)
                moi_post_action("(share selected)", 0);
        });
        check_hresult(factory->ShowShareUIForWindow(window));
        return 1;
    } catch (const hresult_error&) { moi_share_close(); return 0; }
}
