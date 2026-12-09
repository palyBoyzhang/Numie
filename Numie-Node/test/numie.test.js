import {fundedFetch} from './support/funded-fetch.js';
import test from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/app.js";
import { openDatabase } from "../src/numie/database.js";
async function start(databasePath = ":memory:") {
    const app = createApp({ databasePath });
    await new Promise((resolve) => app.listen(0, "127.0.0.1", resolve));
    const base = `http://127.0.0.1:${app.address().port}`;
    return {
        app,
        close: () => new Promise((resolve) => app.close(resolve)),
        async request(path, method = "GET", data, token, headers = {}) {
            const response = await fundedFetch(app,base + "/api/v1" + path, {
                method,
                headers: {
                    "content-type": "application/json",
                    "x-numie-client": "ios",
                    ...(token ? { authorization: `Bearer ${token}` } : {}),
                    ...headers,
                },
                body: data === undefined ? undefined : JSON.stringify(data),
            });
            return {
                status: response.status,
                data: await response.json(),
                cookie: response.headers.get("set-cookie"),
            };
        },
    };
}
const account = (email) => ({
    email,
    password: "secure-test-123",
    profile: {birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'],
        name: "Test user",
        city: "Shanghai",
        bio: "Hello",
        interests: ["Reading"],
    },
});
test("accounts persist, passwords are hashed, sessions revoke and data is isolated", async () => {
    const dir = await mkdtemp(join(tmpdir(), "numie-db-"));
    const file = join(dir, "app.sqlite");
    let server = await start(file);
    try {
        const a = await server.request("/auth/register", "POST", account("one@example.com"));
        assert.equal(a.status, 201);
        assert.equal(a.data.profile.name, "Test user");
        assert.equal(a.data.saved.length, 0);
        const token = a.data.sessionToken;
        assert.match(token, /^[a-f0-9]{64}$/);
        assert.match(a.cookie, /HttpOnly/);
        assert.equal((await server.request("/auth/register", "POST", account("ONE@example.com"))).status, 409);
        assert.equal((await server.request("/auth/login", "POST", {
            email: "one@example.com",
            password: "wrong-password",
        })).status, 401);
        assert.equal((await server.request("/me", "PATCH", { profile: {birthdate:'1990-06-15',gender:'Prefer not to say',interests:['Reading'], name: "Updated", city: "Beijing", bio: "Changed" } }, token)).status, 200);
        const b = await server.request("/auth/register", "POST", account("two@example.com"));
        assert.equal((await server.request("/me", "GET", undefined, b.data.sessionToken)).data
            .profile.name, "Test user");
        await server.close();
        server = await start(file);
        assert.equal((await server.request("/me", "GET", undefined, token)).data.profile.name, "Updated");
        const db = await openDatabase(file);
        const user = await db
            .prepare("SELECT * FROM users WHERE email=?")
            .get("one@example.com");
        assert.match(user.password_hash, /^scrypt\$/);
        assert.ok(!JSON.stringify(user).includes("secure-test-123"));
        assert.equal(await db
            .prepare("SELECT token_hash FROM sessions WHERE token_hash=?")
            .get(token), undefined);
        db.close();
        assert.equal((await server.request("/auth/logout", "POST", {}, token)).status, 200);
        assert.equal((await server.request("/me", "GET", undefined, token)).status, 401);
    }
    finally {
        await server.close();
        await rm(dir, { recursive: true, force: true });
    }
});
test("event ownership, idempotent registration, capacity, favorites and private tickets", async () => {
    const s = await start();
    try {
        const owner = (await s.request("/auth/register", "POST", account("owner@example.com"))).data.sessionToken;
        const member = (await s.request("/auth/register", "POST", account("member@example.com"))).data.sessionToken;
        const group = await s.request("/groups", "POST", { name: "Reading club", city: "Shanghai", description: "Read together" }, owner);
        assert.equal(group.status, 201);
        assert.equal(group.data.joined[0], "Reading club");
        const input = {
            groupId: group.data.id,
            title: "Sunday reading",
            date: "2027-01-03",
            time: "12:00 PM",
            location: "Library",
            description: "Bring a book",
            capacity: 2,
        };
        assert.equal((await s.request("/events", "POST", input, member)).status, 403);
        const event = await s.request("/events", "POST", input, owner);
        assert.equal(event.status, 201);
        const id = event.data.id;
        assert.equal((await s.request(`/events/${id}/registration`, "PUT", { guests: 0 }))
            .status, 401);
        assert.equal((await s.request(`/events/${id}/registration`, "PUT", { guests: 1 }, member)).status, 200);
        const ticket = (await s.request(`/events/${id}/registration`, "GET", undefined, member)).data.ticket.ticket_id;
        assert.equal((await s.request(`/events/${id}/registration`, "PUT", { guests: 1 }, member)).status, 200);
        assert.equal((await s.request(`/events/${id}/registration`, "GET", undefined, member))
            .data.ticket.ticket_id, ticket);
        assert.equal((await s.request(`/events/${id}/registration`, "GET", undefined, owner))
            .status, 404);
        assert.equal((await s.request(`/events/${id}/registration`, "PUT", { guests: 0 }, owner)).status, 409);
        const fav = await s.request(`/events/${id}/favorite`, "PUT", {}, member);
        assert.deepEqual(fav.data.saved, [id]);
        assert.equal((await s.request("/bootstrap", "GET", undefined, owner)).data.saved
            .length, 0);
        assert.equal((await s.request(`/events/${id}/registration`, "DELETE", {}, member))
            .status, 200);
        assert.equal((await s.request(`/events/${id}/registration`, "PUT", { guests: 0 }, owner)).status, 200);
        assert.equal((await s.request(`/events/${id}/registration`, "PUT", { guests: -1 }, member)).status, 422);
        assert.equal((await s.request("/groups", "POST", { name: "Bad", city: "X", description: "Y" }, owner, { origin: "https://evil.invalid" })).status, 403);
    }
    finally {
        await s.close();
    }
});
test("browser login uses HttpOnly cookie without token JSON; logout invalidates it", async () => {
    const s = await start();
    try {
        const result = await s.request("/auth/register", "POST", account("web@example.com"), undefined, { "x-numie-client": "web" });
        assert.equal(result.status, 201);
        assert.equal(result.data.sessionToken, undefined);
        const cookie = result.cookie.split(";")[0];
        assert.equal((await s.request("/me", "GET", undefined, undefined, { cookie })).status, 200);
        await s.request("/auth/logout", "POST", {}, undefined, { cookie });
        assert.equal((await s.request("/me", "GET", undefined, undefined, { cookie })).status, 401);
    }
    finally {
        await s.close();
    }
});
test("concurrent last-seat registrations cannot exceed capacity; drafts survive account reload", async () => {
    const s = await start();
    try {
        const owner = (await s.request("/auth/register", "POST", account("seat-owner@example.com"))).data.sessionToken;
        const member = (await s.request("/auth/register", "POST", account("seat-member@example.com"))).data.sessionToken;
        const group = await s.request("/groups", "POST", { name: "Last seat", city: "Shanghai", description: "Capacity test" }, owner);
        const event = await s.request("/events", "POST", {
            groupId: group.data.id,
            title: "One seat",
            date: "2027-03-01",
            time: "12:00",
            location: "Park",
            description: "One available seat",
            capacity: 1,
        }, owner);
        const responses = await Promise.all([owner, member].map((token) => s.request(`/events/${event.data.id}/registration`, "PUT", { guests: 0 }, token)));
        assert.deepEqual(responses.map((r) => r.status).sort(), [200, 409]);
        const draft = {
            title: "Draft from API",
            description: "",
            date: "",
            location: "",
            group: "Last seat",
        };
        assert.equal((await s.request("/me/draft", "PUT", { draft }, owner)).status, 200);
        assert.equal((await s.request("/bootstrap", "GET", undefined, owner)).data.draft.title, "Draft from API");
        assert.equal((await s.request("/bootstrap", "GET", undefined, member)).data.draft, null);
    }
    finally {
        await s.close();
    }
});
