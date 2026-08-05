# frozen_string_literal: true

module ActiveRecordQueryCounter
  # Data structure with the full details about a transaction, including the queries executed
  # within it. Note that the start and end times are monotonic time and not wall clock time.
  #
  # This object is transient. It is created when a transaction is recorded to build the
  # `transaction_time` notification payload and to derive the retained
  # {ActiveRecordQueryCounter::TransactionInfo}, and is then released so the query details
  # do not accumulate in memory.
  class TransactionDetails
    attr_reader :start_time, :end_time, :trace, :queries, :gc_time, :cpu_time

    def initialize(start_time:, end_time:, trace:, queries: [], gc_time: 0.0, cpu_time: 0.0)
      @start_time = start_time
      @end_time = end_time
      @trace = trace
      @queries = queries
      @gc_time = gc_time
      @cpu_time = cpu_time
    end

    # Return the time spent in the transaction.
    #
    # @return [Float]
    def elapsed_time
      end_time - start_time
    end

    # Return the number of queries executed within the transaction.
    #
    # @return [Integer]
    def query_count
      queries.size
    end

    # Estimate the time the transaction was open but not spent executing queries, running Ruby
    # code, or paused for garbage collection. A large value indicates the process was waiting
    # on something other than the database (an HTTP request, a sleep, a lock, etc.) while it
    # held the transaction open.
    #
    # The wall clock time of each query is subtracted first since it already includes any GC
    # and CPU time that occurred while the query ran. Only the GC and CPU time that occurred
    # outside of queries is then subtracted from the remainder. GC and CPU time normally cover
    # distinct intervals, but they overlap when this thread triggers a GC; when subtracting
    # both would drive the result negative, only the larger of the two is subtracted so the
    # shared interval is removed once (the same heuristic used for the query time). The result
    # is clamped so it is never negative and never exceeds the elapsed time.
    #
    # @return [Float]
    def idle_time
      return 0.0 if elapsed_time <= 0.0

      queries_elapsed_time = 0.0
      queries_gc_time = 0.0
      queries_cpu_time = 0.0
      queries.each do |query|
        queries_elapsed_time += query.elapsed_time
        queries_gc_time += query.gc_time
        queries_cpu_time += query.cpu_time
      end

      remaining_time = elapsed_time - queries_elapsed_time
      return 0.0 if remaining_time <= 0.0

      other_gc_time = (gc_time - queries_gc_time).clamp(0.0, remaining_time)
      other_cpu_time = (cpu_time - queries_cpu_time).clamp(0.0, remaining_time)

      idle_time = remaining_time - (other_gc_time + other_cpu_time)
      idle_time = remaining_time - [other_gc_time, other_cpu_time].max if idle_time.negative?
      idle_time.clamp(0.0, remaining_time)
    end
  end
end
