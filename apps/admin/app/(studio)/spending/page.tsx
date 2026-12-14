import { requireSection } from '@/src/lib/auth/session';
import { Spending } from './spending';

export const dynamic = 'force-dynamic';
export const metadata = { title: 'Spending' };

export default async function SpendingPage() {
  await requireSection('spending');
  return <Spending />;
}
