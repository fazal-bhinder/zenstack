corepack enable; pnpm install --frozen-lockfile > /tmp/i.log 2>&1 || { tail -20 /tmp/i.log; exit 1; }
F=packages/orm/src/client/executor/name-mapper.ts; T=tests/regression/test/issue-2986.test.ts
[ $SHARD = 1 ] && { git checkout -q HEAD~2 -- $F; echo BASE CODE; }
cat > tests/regression/test/probe.test.ts <<'T'
import { createPolicyTestClient, createTestClient } from '@zenstackhq/testtools';
import { describe, it } from 'vitest';
const S = `
enum Status {
    ZED @map('zed')
    ABE @map('abe')
}
model Post {
    id     Int    @id
    status Status
    @@allow('all', true)
}
`;
describe('probe', () => {
    it('distinct', async () => {
        for (const [n, make] of [['plain', createTestClient], ['policy', createPolicyTestClient]] as const) {
            const db: any = await make(S);
            await db.$qb.insertInto('Post').values([{ id: 1, status: 'ABE' }, { id: 2, status: 'ZED' }]).execute();
            for (const [q, f] of [
                ['selectAll', () => db.$qb.selectFrom('Post').selectAll().distinct().orderBy('status')],
                ['select', () => db.$qb.selectFrom('Post').select(['status']).distinct().orderBy('status')],
                ['nodistinct', () => db.$qb.selectFrom('Post').selectAll().orderBy('status')],
            ] as const) {
                try { console.log('PROBE', n, q, JSON.stringify(await f().execute())); }
                catch (e: any) { console.log('PROBE', n, q, 'ERR', e.cause?.code ?? e.code, String(e.cause?.message ?? e.message).slice(0, 200).replace(/\n/g, ' ')); }
            }
        }
    });
});
T
npm i -g bun > /dev/null 2>&1; pnpm run build > /tmp/b.log 2>&1 || { tail -30 /tmp/b.log; exit 1; }
pnpm tsx packages/cli/scripts/post-build.ts
export TEST_DB_PROVIDER=postgresql
docker run -d --name pg -e POSTGRES_PASSWORD=postgres -p 5432:5432 postgres; for i in $(seq 60); do docker exec pg pg_isready -h 127.0.0.1 && break; sleep 1; done
cd tests/regression; npx vitest run probe > /tmp/t.log 2>&1 || true; grep PROBE /tmp/t.log || tail -60 /tmp/t.log
