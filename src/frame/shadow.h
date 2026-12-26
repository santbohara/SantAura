#pragma once

#include <KDecoration3/DecorationShadow>
#include <memory>

// One soft shadow per state, shared by every window.
std::shared_ptr<KDecoration3::DecorationShadow> windowShadow(bool active);
