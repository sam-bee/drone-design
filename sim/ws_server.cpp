#include "ws_server.hpp"

#include <boost/asio/ip/tcp.hpp>
#include <boost/asio/post.hpp>
#include <boost/asio/steady_timer.hpp>
#include <boost/beast/core.hpp>
#include <boost/beast/websocket.hpp>
#include <nlohmann/json.hpp>

#include <chrono>
#include <iostream>
#include <memory>
#include <set>
#include <string>
#include <vector>

namespace asio = boost::asio;
namespace beast = boost::beast;
namespace websocket = beast::websocket;
using tcp = asio::ip::tcp;

namespace {

constexpr auto kBroadcastInterval = std::chrono::milliseconds(16);

std::string serialize_snapshot(const SimSnapshot& snap) {
    nlohmann::json msg = {
        {"type", "state"},
        {"playing", snap.playing},
        {"timeSec", snap.time_sec},
        {"gpu", snap.gpu_name},
        {"rpms", snap.rpms},
        {"commandedRpms", snap.commanded_rpms},
        {"anglesRad", snap.angles_rad},
        {"pose", {
            {"positionMm", snap.pos_origin_mm},
            {"cgWorldMm", snap.pos_cg_mm},
            {"quaternion", {
                {"w", snap.quat[0]},
                {"x", snap.quat[1]},
                {"y", snap.quat[2]},
                {"z", snap.quat[3]},
            }},
        }},
        {"velocityMps", snap.vel_cg_mps},
        {"angularVelocityRadS", snap.omega_body_rad_s},
        {"forces", {
            {"thrustN", snap.thrust_total_n},
            {"groundReactionN", snap.ground_reaction_n},
            {"inContact", snap.in_ground_contact},
        }},
    };
    if (snap.mass.loaded) {
        msg["mass"] = {
            {"massKg", snap.mass.mass_kg},
            {"gravityMps2", snap.mass.gravity_mps2},
            {"weightN", snap.mass.weight_n},
            {"centerOfGravityMm", snap.mass.cg_mm},
            {"inertiaTensorKgM2", {
                {snap.mass.inertia_kg_m2[0], snap.mass.inertia_kg_m2[1], snap.mass.inertia_kg_m2[2]},
                {snap.mass.inertia_kg_m2[3], snap.mass.inertia_kg_m2[4], snap.mass.inertia_kg_m2[5]},
                {snap.mass.inertia_kg_m2[6], snap.mass.inertia_kg_m2[7], snap.mass.inertia_kg_m2[8]},
            }},
        };
    }
    return msg.dump();
}

void handle_command(SharedState& state, const std::string& payload) {
    nlohmann::json msg;
    try {
        msg = nlohmann::json::parse(payload);
    } catch (...) {
        return;
    }
    if (!msg.is_object() || !msg.contains("type") || !msg["type"].is_string()) {
        return;
    }

    const std::string type = msg["type"].get<std::string>();
    if (type == "play") {
        state.set_playing(true);
    } else if (type == "pause") {
        state.set_playing(false);
    } else if (type == "reset") {
        state.request_reset();
    } else if (type == "set_rpm") {
        if (msg.contains("index") && msg["index"].is_number_integer() &&
            msg.contains("rpm") && msg["rpm"].is_number()) {
            const auto index = msg["index"].get<int64_t>();
            if (index >= 0) {
                state.set_rpm(static_cast<size_t>(index), msg["rpm"].get<float>());
            }
        }
    } else if (type == "set_rpms") {
        if (msg.contains("rpms") && msg["rpms"].is_array()) {
            std::vector<float> rpms;
            rpms.reserve(msg["rpms"].size());
            for (const auto& v : msg["rpms"]) {
                if (!v.is_number()) return;
                rpms.push_back(v.get<float>());
            }
            state.set_rpms(rpms);
        }
    }
}

class Session;

struct SessionRegistry {
    std::set<std::shared_ptr<Session>> sessions;
};

class Session : public std::enable_shared_from_this<Session> {
public:
    Session(tcp::socket socket, SharedState& state, SessionRegistry& registry)
        : ws_(std::move(socket)), state_(state), registry_(registry) {}

    void start() {
        ws_.set_option(websocket::stream_base::timeout::suggested(beast::role_type::server));
        ws_.text(true);
        ws_.async_accept([self = shared_from_this()](beast::error_code ec) {
            if (ec) return;
            self->registry_.sessions.insert(self);
            self->send(std::make_shared<std::string>(serialize_snapshot(self->state_.read_snapshot())));
            self->do_read();
        });
    }

    // All session calls happen on the single WebSocket io_context thread.
    void send(std::shared_ptr<std::string> payload) {
        if (writing_) {
            // Keep only the newest state snapshot if this client is lagging.
            pending_ = std::move(payload);
            return;
        }
        start_write(std::move(payload));
    }

    void close() {
        beast::error_code ec;
        ws_.next_layer().socket().close(ec);
    }

private:
    void start_write(std::shared_ptr<std::string> payload) {
        writing_ = true;
        current_ = std::move(payload);
        ws_.async_write(
            asio::buffer(*current_),
            [self = shared_from_this()](beast::error_code ec, std::size_t) {
                self->writing_ = false;
                self->current_.reset();
                if (ec) {
                    self->registry_.sessions.erase(self);
                    return;
                }
                if (self->pending_) {
                    auto next = std::move(self->pending_);
                    self->start_write(std::move(next));
                }
            });
    }

    void do_read() {
        ws_.async_read(buffer_, [self = shared_from_this()](beast::error_code ec, std::size_t) {
            if (ec) {
                self->registry_.sessions.erase(self);
                return;
            }
            std::string payload = beast::buffers_to_string(self->buffer_.data());
            self->buffer_.consume(self->buffer_.size());
            handle_command(self->state_, payload);
            self->do_read();
        });
    }

    websocket::stream<beast::tcp_stream> ws_;
    beast::flat_buffer buffer_;
    SharedState& state_;
    SessionRegistry& registry_;
    bool writing_ = false;
    std::shared_ptr<std::string> current_;
    std::shared_ptr<std::string> pending_;
};

}  // namespace

struct WebSocketServer::Impl {
    SharedState& state;
    asio::io_context ioc{1};
    tcp::acceptor acceptor;
    asio::steady_timer broadcast_timer;
    SessionRegistry registry;
    uint64_t last_broadcast_revision = 0;

    Impl(SharedState& s, uint16_t port)
        : state(s),
          acceptor(ioc, tcp::endpoint(tcp::v4(), port)),
          broadcast_timer(ioc) {
        acceptor.set_option(asio::socket_base::reuse_address(true));
    }

    void do_accept() {
        acceptor.async_accept([this](beast::error_code ec, tcp::socket socket) {
            if (!ec) {
                std::make_shared<Session>(std::move(socket), state, registry)->start();
            }
            if (acceptor.is_open()) {
                do_accept();
            }
        });
    }

    void schedule_broadcast() {
        broadcast_timer.expires_after(kBroadcastInterval);
        broadcast_timer.async_wait([this](beast::error_code ec) {
            if (ec) return;
            const SimSnapshot snap = state.read_snapshot();
            if (snap.revision != last_broadcast_revision && !registry.sessions.empty()) {
                last_broadcast_revision = snap.revision;
                auto payload = std::make_shared<std::string>(serialize_snapshot(snap));
                for (const auto& session : registry.sessions) {
                    session->send(payload);
                }
            }
            schedule_broadcast();
        });
    }
};

WebSocketServer::WebSocketServer(SharedState& state, uint16_t port)
    : impl_(new Impl(state, port)) {}

WebSocketServer::~WebSocketServer() {
    delete impl_;
}

void WebSocketServer::run() {
    impl_->do_accept();
    impl_->schedule_broadcast();
    impl_->ioc.run();
}

void WebSocketServer::stop() {
    asio::post(impl_->ioc, [this]() {
        beast::error_code ec;
        impl_->acceptor.close(ec);
        impl_->broadcast_timer.cancel();
        for (const auto& session : impl_->registry.sessions) {
            session->close();
        }
        impl_->registry.sessions.clear();
        impl_->ioc.stop();
    });
}
