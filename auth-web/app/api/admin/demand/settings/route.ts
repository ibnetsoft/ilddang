import { createClient } from '@supabase/supabase-js'
import { NextResponse } from 'next/server'
import { requireSuperAdmin, isAuthResponse } from '../../../_auth'

const getAdmin = () => createClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.SUPABASE_SERVICE_ROLE_KEY!,
    { auth: { persistSession: false } }
)

// GET: Get rebalancing settings
export async function GET(req: Request) {
    try {
        const requester = await requireSuperAdmin(req)
        if (isAuthResponse(requester)) return requester

        const supabase = getAdmin()
        const { data, error } = await supabase
            .from('payout_rebalancing_settings')
            .select('*')
            .single()

        if (error) throw error

        return NextResponse.json({ settings: data })
    } catch (e: any) {
        console.error('Failed to get rebalancing settings:', e)
        return NextResponse.json({ error: e.message }, { status: 500 })
    }
}

// POST: Update rebalancing settings
export async function POST(req: Request) {
    try {
        const requester = await requireSuperAdmin(req)
        if (isAuthResponse(requester)) return requester

        const body = await req.json()
        const supabase = getAdmin()

        const { data, error } = await supabase
            .from('payout_rebalancing_settings')
            .update({
                ...body,
                updated_at: new Date().toISOString()
            })
            .eq('id', body.id)
            .select()
            .single()

        if (error) throw error

        return NextResponse.json({ success: true, settings: data })
    } catch (e: any) {
        console.error('Failed to update rebalancing settings:', e)
        return NextResponse.json({ error: e.message }, { status: 500 })
    }
}