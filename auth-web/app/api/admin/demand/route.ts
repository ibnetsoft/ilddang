import { createClient } from '@supabase/supabase-js'
import { NextResponse } from 'next/server'
import { requireAdmin, requireSuperAdmin, isAuthResponse } from '../../_auth'

const getAdmin = () => createClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.SUPABASE_SERVICE_ROLE_KEY!,
    { auth: { persistSession: false } }
)

// GET: Get demand analytics data
export async function GET(req: Request) {
    try {
        const requester = await requireAdmin(req)
        if (isAuthResponse(requester)) return requester

        const { searchParams } = new URL(req.url)
        const days = parseInt(searchParams.get('days') || '7')
        const categoryId = searchParams.get('categoryId')

        const supabase = getAdmin()
        const endDate = new Date()
        const startDate = new Date()
        startDate.setDate(startDate.getDate() - days)

        // Fetch analytics data
        let query = supabase
            .from('payout_demand_analytics')
            .select('*')
            .gte('period_start', startDate.toISOString())
            .order('period_start', { ascending: false })

        if (categoryId && categoryId !== 'all') {
            query = query.eq('category_id', categoryId)
        }

        const { data, error } = await query
        if (error) throw error

        // Calculate aggregate stats
        const stats = calculateDemandStats(data || [])

        // Get settings
        const { data: settingsData } = await supabase
            .from('payout_rebalancing_settings')
            .select('*')
            .single()

        return NextResponse.json({ analytics: data || [], stats, settings: settingsData })
    } catch (e: any) {
        console.error('Failed to get demand analytics:', e)
        return NextResponse.json({ error: e.message }, { status: 500 })
    }
}

// POST: Trigger manual demand analysis
export async function POST(req: Request) {
    try {
        const requester = await requireSuperAdmin(req)
        if (isAuthResponse(requester)) return requester

        const { days = 7 } = await req.json()
        const supabase = getAdmin()

        // Run demand analysis
        const analytics = await analyzeDemand(supabase, days, requester.user?.email)

        return NextResponse.json({
            success: true,
            analytics,
            message: `Analyzed ${analytics.length} category-periods`
        })
    } catch (e: any) {
        console.error('Failed to run demand analysis:', e)
        return NextResponse.json({ error: e.message }, { status: 500 })
    }
}

function calculateDemandStats(analytics: any[]) {
    if (!analytics.length) {
        return {
            totalCategories: 0,
            avgClaimRate: 0,
            avgMultiplier: 0,
            highDemandCategories: 0,
            lowDemandCategories: 0,
            totalTopics: 0,
            totalClaimed: 0
        }
    }

    const claimRates = analytics.map(a => parseFloat(a.claim_rate || 0))
    const multipliers = analytics.map(a => parseFloat(a.current_multiplier || 1.0))
    const totalTopics = analytics.reduce((sum, a) => sum + (a.total_topics_available || 0), 0)
    const totalClaimed = analytics.reduce((sum, a) => sum + (a.total_topics_claimed || 0), 0)

    const highDemand = analytics.filter(a => parseFloat(a.claim_rate || 0) > 80).length
    const lowDemand = analytics.filter(a => parseFloat(a.claim_rate || 0) < 30).length

    return {
        totalCategories: new Set(analytics.map(a => a.category_id)).size,
        avgClaimRate: claimRates.length ? claimRates.reduce((a, b) => a + b, 0) / claimRates.length : 0,
        avgMultiplier: multipliers.length ? multipliers.reduce((a, b) => a + b, 0) / multipliers.length : 0,
        highDemandCategories: highDemand,
        lowDemandCategories: lowDemand,
        totalTopics,
        totalClaimed
    }
}

async function analyzeDemand(supabase: any, days: number, adminEmail: string) {
    const endDate = new Date()
    const startDate = new Date()
    startDate.setDate(startDate.getDate() - days)

    // Get all categories
    const { data: categories } = await supabase
        .from('categories')
        .select('id,name,language')
        .order('name')

    const analytics = []

    for (const cat of categories || []) {
        // Get topics in this category for the period
        const { data: topics } = await supabase
            .from('topics_queue')
            .select('id,status,assigned_at,completed_at,estimated_payout')
            .eq('category_id', cat.id)
            .gte('created_at', startDate.toISOString())
            .lte('created_at', endDate.toISOString())

        const totalAvailable = topics?.length || 0
        const claimedTopics = topics?.filter(t => t.status === 'assigned' || t.status === 'completed') || []
        const totalClaimed = claimedTopics.length

        // Calculate claim rate
        const claimRate = totalAvailable > 0 ? (totalClaimed / totalAvailable) * 100 : 0

        // Calculate average completion time
        const completedTopics = topics?.filter(t => t.status === 'completed' && t.assigned_at && t.completed_at) || []
        const avgCompletionHours = completedTopics.length > 0
            ? completedTopics.reduce((sum, t) => {
                const assigned = new Date(t.assigned_at)
                const completed = new Date(t.completed_at)
                return sum + (completed.getTime() - assigned.getTime()) / (1000 * 60 * 60)
            }, 0) / completedTopics.length
            : 0

        // Calculate average payout
        const avgPayout = totalAvailable > 0
            ? (topics?.reduce((sum, t) => sum + (t.estimated_payout || 0), 0) || 0) / totalAvailable
            : 0

        // Get current multiplier from boosts
        const { data: boosts } = await supabase
            .from('category_priority_boosts')
            .select('boost_multiplier')
            .eq('category_id', cat.id)
            .maybeSingle()

        const currentMultiplier = boosts?.boost_multiplier || 1.0

        // Calculate priority score
        const priorityScore = calculatePriorityScore(claimRate, avgCompletionHours)

        // Get settings
        const { data: settings } = await supabase
            .from('payout_rebalancing_settings')
            .select('min_multiplier,max_multiplier,claim_rate_threshold_low,claim_rate_threshold_high')
            .single()

        // Calculate recommended multiplier
        const recommendedMultiplier = calculateRecommendedMultiplier(
            claimRate,
            priorityScore,
            settings || {}
        )

        analytics.push({
            category_id: cat.id,
            category_name: cat.name,
            language: cat.language,
            period_start: startDate.toISOString(),
            period_end: endDate.toISOString(),
            period_type: 'daily',
            total_topics_available: totalAvailable,
            total_topics_claimed: totalClaimed,
            claim_rate: claimRate.toFixed(2),
            avg_completion_hours: avgCompletionHours.toFixed(2),
            avg_payout: avgPayout,
            current_multiplier: currentMultiplier,
            recommended_multiplier: recommendedMultiplier,
            priority_score: priorityScore
        })
    }

    // Upsert analytics data
    await Promise.all(analytics.map(a =>
        supabase
            .from('payout_demand_analytics')
            .upsert(a, { onConflict: 'category_id,period_start' })
    ))

    // Log the analysis
    await supabase.from('payout_rebalance_logs').insert({
        admin_email: adminEmail,
        categories_analyzed: analytics.length,
        analysis_days: days,
        timestamp: new Date().toISOString()
    })

    return analytics
}

function calculatePriorityScore(claimRate: number, avgCompletionHours: number): number {
    // Lower claim rate = higher priority
    // Longer completion = higher priority
    const claimScore = Math.max(0, 100 - claimRate)
    const completionScore = Math.min(100, avgCompletionHours / 24 * 100)
    return Math.round((claimScore * 0.6) + (completionScore * 0.4))
}

function calculateRecommendedMultiplier(claimRate: number, priorityScore: number, settings: any): number {
    let multiplier = 1.0

    const minMult = parseFloat(settings?.min_multiplier || 0.5)
    const maxMult = parseFloat(settings?.max_multiplier || 2.0)
    const lowThreshold = parseFloat(settings?.claim_rate_threshold_low || 10)
    const highThreshold = parseFloat(settings?.claim_rate_threshold_high || 50)

    // Boost low-claim categories
    if (claimRate < lowThreshold) multiplier = 1.5
    else if (claimRate < 30) multiplier = 1.2
    else if (claimRate > highThreshold) multiplier = 0.9
    else if (claimRate > 80) multiplier = 0.7

    // Apply priority score adjustment
    if (priorityScore > 70) multiplier *= 1.2
    else if (priorityScore > 50) multiplier *= 1.1

    // Clamp to range
    return Math.max(minMult, Math.min(maxMult, multiplier))
}