#pragma once

#include "state.hpp"

#include <cstdint>

class WebSocketServer {
public:
    WebSocketServer(SharedState& state, uint16_t port);
    ~WebSocketServer();

    WebSocketServer(const WebSocketServer&) = delete;
    WebSocketServer& operator=(const WebSocketServer&) = delete;

    // Runs the Boost.Asio event loop on the calling thread until stop() is invoked.
    void run();
    void stop();

private:
    struct Impl;
    Impl* impl_;
};
