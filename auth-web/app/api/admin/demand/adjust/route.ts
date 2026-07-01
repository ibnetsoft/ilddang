import { createClient } from '@supabase/supabase-js'
import { NextResponse } from 'next/server'
import { requireSuperAdmin, isAuthResponse } from '../../../_auth'

const getAdmin = () => createClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.SUPABASE_SERVICE_ROLE_KEY!,
    { auth: { persistSession: false } }
)

// POST: Manual payout adjustment
export async function POST(req: Request) {
    try {
        const requester = await requireSuperAdmin(req)
        if (isAuthResponse(requester)) return requester

        const { categoryId, newMultiplier, reason } = await req.json()
        const supabase = getAdmin()

        // Get current boost
        const { data: currentBoost } = await supabase
            .from('category_priority_boosts')
            .select('*')
            .eq('category_id', categoryId)
            .maybeSingle()

        const oldMultiplier = currentBoost?.boost_multiplier || 1.0

        // Update or insert boost
        const { error: boostError } = await supabase
            .from('category_priority_boosts')
            .upsert({
                category_id: categoryId,
                boost_multiplier: newMultiplier,
                reason,
                created_by: requester.user?.email || 'admin',
                updated_at: new Date().toISOString()
            }, { onConflict: 'category_id' })

        if (boostError) throw boostError

        // Get category info
        const { data: category } = await supabase
            .from('categories')
            .select('name,language')
            .eq('id', categoryId)
            .single()

        // Log adjustment
        const adjustmentPercent = ((newMultiplier - oldMultiplier) / oldMultiplier * 100).toFixed(2)
        await supabase
            .from('payout_adjustment_history')
            .insert({
                category_id: categoryId,
                category_name: category?.name,
                language: category?.language,
                adjustment_type: 'manual',
                old_multiplier: oldMultiplier,
                new_multiplier: newMultiplier,
                adjustment_percent: parseFloat(adjustmentPercent),
                reason,
                adjusted_by: requester.user?.email || 'admin',
                adjustment_source: 'admin',
                trigger_type: 'manual'
            })

        return NextResponse.json({
            success: true,
            oldMultiplier,
            newMultiplier,
            adjustmentPercent: parseFloat(adjustmentPercent)
        })
    } catch (e: any) {
        console.error('Failed to adjust payout:', e)
        return NextResponse.json({ error: e.message }, { status: 500 })
    }
}