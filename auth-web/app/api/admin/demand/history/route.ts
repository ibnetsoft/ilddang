import { createClient } from '@supabase/supabase-js'
import { NextResponse } from 'next/server'
import { requireAdmin, isAuthResponse } from '../../../_auth'

const getAdmin = () => createClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.SUPABASE_SERVICE_ROLE_KEY!,
    { auth: { persistSession: false } }
)

// GET: Get adjustment history
export async function GET(req: Request) {
    try {
        const requester = await requireAdmin(req)
        if (isAuthResponse(requester)) return requester

        const { searchParams } = new URL(req.url)
        const limit = parseInt(searchParams.get('limit') || '50')
        const offset = parseInt(searchParams.get('offset') || '0')
        const categoryId = searchParams.get('categoryId')
        const adjustmentType = searchParams.get('type')

        const supabase = getAdmin()
        let query = supabase
            .from('payout_adjustment_history')
            .select('*')
            .order('created_at', { ascending: false })

        if (categoryId && categoryId !== 'all') {
            query = query.eq('category_id', categoryId)
        }
        if (adjustmentType && adjustmentType !== 'all') {
            query = query.eq('adjustment_type', adjustmentType)
        }

        // Get total count
        const { count } = await query.clone()

        // Apply pagination
        const { data, error } = await query.range(offset, offset + limit - 1)

        if (error) throw error

        return NextResponse.json({
            history: data || [],
            total: count || 0,
            page: Math.floor(offset / limit) + 1,
            pages: Math.ceil((count || 0) / limit)
        })
    } catch (e: any) {
        console.error('Failed to get adjustment history:', e)
        return NextResponse.json({ error: e.message }, { status: 500 })
    }
}